#!/usr/bin/env python3
"""Seeds a throwaway dev stack for the release checks (docs/release-checks.md).

Adds root folders, two movies and one series, makes qBittorrent the download client of Radarr, and
pushes one release of a made-up torrent so that there is a queue item and a grab in the history.
The torrent has a random hash, so nothing is ever downloaded.

Run it once, against a fresh stack only:

    seed.py --project NAME --out FILE [--radarr-port N] [--sonarr-port N] [--qbittorrent-port N]

FILE gets the keys and the password as JSON. Keep it under build/, which git ignores.
"""

import argparse
import http.cookiejar
import json
import re
import secrets
import subprocess
import time
import urllib.error
import urllib.parse
import urllib.request


def docker(*args):
    return subprocess.run(["docker", *args], check=True, capture_output=True, text=True)


def api_key(project, service):
    out = docker("exec", f"{project}_{service}_1", "cat", "/config/config.xml").stdout
    return re.search(r"<ApiKey>(.+)</ApiKey>", out).group(1)


def call(base, key, path, body=None):
    request = urllib.request.Request(
        f"{base}/api/v3/{path}",
        data=None if body is None else json.dumps(body).encode(),
        headers={"X-Api-Key": key, "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(request, timeout=90) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        raise SystemExit(f"{path}: {error.code} {error.read()[:600]}") from None


def push_release(radarr, key, movie):
    """A release of a torrent that does not exist: a queue item, and a grab in the history."""
    title = f"{movie['title'].replace(' ', '.')}.{movie['year']}.1080p.WEB-DL.x264-GATE"
    title += secrets.token_hex(2).upper()
    pushed = call(
        radarr,
        key,
        "release/push",
        {
            "title": title,
            "magnetUrl": f"magnet:?xt=urn:btih:{secrets.token_hex(20)}&dn={title}",
            "protocol": "torrent",
            "publishDate": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
            "indexer": "gate",
        },
    )
    print("release push:", [(r.get("approved"), r.get("rejections")) for r in pushed])
    if not any(r.get("approved") for r in pushed):
        raise SystemExit("the release was not taken: there is no queue item to check")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--radarr-port", type=int, default=7878)
    parser.add_argument("--sonarr-port", type=int, default=8989)
    parser.add_argument("--qbittorrent-port", type=int, default=8080)
    parser.add_argument(
        "--push-only", action="store_true", help="only push another release, to refill the queue"
    )
    args = parser.parse_args()

    radarr = f"http://127.0.0.1:{args.radarr_port}"
    sonarr = f"http://127.0.0.1:{args.sonarr_port}"
    qbittorrent = f"http://127.0.0.1:{args.qbittorrent_port}"
    radarr_key = api_key(args.project, "radarr")
    sonarr_key = api_key(args.project, "sonarr")
    if args.push_only:
        movies = call(radarr, radarr_key, "movie")
        push_release(radarr, radarr_key, next(m for m in movies if m["tmdbId"] == 10378))
        return
    password = "Zq-gate-" + secrets.token_hex(8)

    # qBittorrent: replace the session password it logged with one of our own.
    logs = docker("logs", f"{args.project}_qbittorrent_1")
    temporary = re.findall(
        r"temporary password is provided for this session: *(\w+)", logs.stdout + logs.stderr
    )[-1]
    opener = urllib.request.build_opener(
        urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar())
    )

    def qb(path, fields):
        request = urllib.request.Request(
            f"{qbittorrent}/api/v2/{path}",
            data=urllib.parse.urlencode(fields).encode(),
            headers={"Referer": qbittorrent},
        )
        with opener.open(request, timeout=30) as response:
            return response.read().decode()

    if qb("auth/login", {"username": "admin", "password": temporary}) == "Fails.":
        raise SystemExit("qBittorrent refused the session password")
    qb("app/setPreferences", {"json": json.dumps({"web_ui_password": password})})

    for base, key, path in ((radarr, radarr_key, "/data/movies"), (sonarr, sonarr_key, "/data/tv")):
        call(base, key, "rootfolder", {"path": path})

    profile = call(radarr, radarr_key, "qualityprofile")[0]["id"]
    movies = []
    for tmdb in (10378, 45745):  # Big Buck Bunny, Sintel: freely licensed films.
        found = call(radarr, radarr_key, f"movie/lookup/tmdb?tmdbId={tmdb}")
        found.update(
            qualityProfileId=profile,
            rootFolderPath="/data/movies",
            monitored=True,
            minimumAvailability="released",
            addOptions={"searchForMovie": False},
        )
        movies.append(call(radarr, radarr_key, "movie", found))

    series = call(sonarr, sonarr_key, "series/lookup?term=Pioneer+One")[0]
    series.update(
        qualityProfileId=call(sonarr, sonarr_key, "qualityprofile")[0]["id"],
        rootFolderPath="/data/tv",
        monitored=True,
        seasonFolder=True,
        addOptions={"monitor": "all", "searchForMissingEpisodes": False},
    )
    call(sonarr, sonarr_key, "series", series)

    schema = next(
        s for s in call(radarr, radarr_key, "downloadclient/schema")
        if s["implementation"] == "QBittorrent"
    )
    values = {
        "host": "qbittorrent",
        "port": args.qbittorrent_port,
        "username": "admin",
        "password": password,
        "movieCategory": "radarr",
    }
    for field in schema["fields"]:
        if field["name"] in values:
            field["value"] = values[field["name"]]
    schema.update(name="qBittorrent", enable=True)
    call(radarr, radarr_key, "downloadclient", schema)

    time.sleep(5)
    push_release(radarr, radarr_key, movies[0])

    with open(args.out, "w") as out:
        json.dump({"radarr": radarr_key, "sonarr": sonarr_key, "qbittorrent": password}, out)


if __name__ == "__main__":
    main()
