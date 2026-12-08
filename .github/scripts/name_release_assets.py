import hashlib
import os
import pathlib
import re
import shutil
import subprocess
import sys

BUILT = re.compile(r"app-(.+)-release\.apk\Z")
COMMIT = re.compile(r"[0-9a-f]{40}\Z")


def prefix(tag, commit):
    if not COMMIT.match(commit):
        raise ValueError(f"{commit!r} is not a full commit SHA")
    return f"arr-client-{tag}-{commit[:7]}"


def collect(tag, commit, built, dist):
    stem = prefix(tag, commit)
    apks = sorted(built.glob("*.apk"))
    if not apks:
        raise ValueError(f"no APKs in {built}")
    named = {}
    for apk in apks:
        match = BUILT.match(apk.name)
        if not match:
            raise ValueError(f"{apk.name} is not app-<abi>-release.apk")
        named[f"{stem}-{match.group(1)}.apk"] = apk
    dist.mkdir(parents=True)
    sums = []
    for name, apk in named.items():
        shutil.copyfile(apk, dist / name)
        sums.append(f"{hashlib.sha256((dist / name).read_bytes()).hexdigest()}  {name}\n")
    (dist / "SHA256SUMS").write_text("".join(sums), encoding="utf-8")
    return list(named)


def main():
    tag, built, dist = sys.argv[1], pathlib.Path(sys.argv[2]), pathlib.Path(sys.argv[3])
    head = subprocess.run(["git", "rev-parse", "--verify", "HEAD"], check=True, capture_output=True, text=True)
    commit = head.stdout.strip()
    try:
        names = collect(tag, commit, built, dist)
    except ValueError as error:
        sys.exit(str(error))
    print("\n".join(names))
    output = os.environ.get("GITHUB_OUTPUT")
    if output:
        with open(output, "a", encoding="utf-8") as file:
            file.write(f"prefix={prefix(tag, commit)}\n")


if __name__ == "__main__":
    main()
