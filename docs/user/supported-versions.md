# Supported versions

## The app

Android 8.0 or later. There is no iOS, desktop or web version.

## Services

The minimums below are what the app enforces and aims to support. **Only Sonarr is verified.** The
[verification matrix](../verification-matrix.md), which records what has been checked, marks Sonarr
verified (4.0.0.748 and 5.0.0.3041, in seven rounds on an emulator; what only a person can check is
listed and not claimed), Radarr, Lidarr, Readarr, Bookshelf, Prowlarr, Bazarr and qBittorrent partly verified and
every other row unverified, except Seerr 3.5.2 and Jellyseerr 2.7.3, which are partly verified after one round of the app's requests against throwaway
servers (v0.9.0-beta.1 includes that work; no Seerr screen was run on a phone or an emulator, and Overseerr was only probed). Readarr was run as 0.4.18.2805 and Bookshelf as 0.4.21.182, against the servers
without a screen; no other version was run. Prowlarr was run as 3.1.0.5799 and 1.17.2.4511, and refusals
of older versions as 1.0.1.2220, against throwaway servers without a screen. Before Prowlarr 1.17 a grab that
failed answered as if it had worked and the download client you chose was ignored, so the app refuses those
versions. Bazarr was run as 1.6.2 and 1.5.0 (and 1.4.5, which the app refuses), against throwaway servers with a
local subtitle provider only, without a screen; no real subtitle provider was reached and no other version was run.
Lidarr was run as 2.0.7.3849 and 3.1.6.5079 in three rounds against throwaway servers (the second with a first look at most screens on an emulator),
and no other version was run; 2.0.0 to 2.0.6 are refused and everything from 3.2 on was not run.
Since then the app sends no change to a Lidarr artist or a Readarr author while the server refreshes it (reproduced on Lidarr 3.1.6.5079 and Readarr
0.4.18.2805; not run on a screen), and a manual import warns before it is sent and reports after when files were lost, which the app cannot prevent. Readarr
and Bookshelf remain only partly verified: adapters only, no screen. The Bazarr upload of a subtitle file was sent to Bazarr 1.6.2 and 1.5.0 with
`curl`, not from the app and with no real provider. qBittorrent's requests (sign-in, the feed, details, files, trackers, the Status page reads) were run through the app's adapters
against six real servers, 4.4.3.1 to 5.3.1; its screens were tested on recordings only and none was run on a phone or an emulator.

| Service | Minimum | Newer-version notice above | Status |
|---|---|---|---|
| Sonarr | 4.0 | 4.0.20.3014 | Verified |
| Radarr | 5.6 | 7.0.3.10918 | Partly verified |
| Lidarr | 2.0.7 | 3.1.6.5079 | Partly verified |
| Readarr | 0.4 | 0.4.21.182 | Partly verified |
| Prowlarr | 1.17.2.4511 | 3.1.0.5799 | Partly verified |
| Bazarr | 1.5 | 1.6.2 | Partly verified |
| Seerr | 3.0 | 3.5.2 | Partly verified |
| qBittorrent | 4.4 | 5.3.1 | Partly verified |

Best effort, which means they are meant to work but are not promised:

| Service | Versions | Newer-version notice above | Status |
|---|---|---|---|
| Sonarr 5 beta, through its v3-compatible interface | 5 | 4.0.20.3014 | Verified |
| Bookshelf, a fork of Readarr with the same API (add it as Readarr) | Not specified | As Readarr | Partly verified |
| Overseerr (add it as Seerr) | 1.34 and later | 1.35.0 | Unverified |
| Jellyseerr (add it as Seerr) | 2.x | 2.7.3 | Partly verified |

- A server **older** than the minimum is reported as **Server version not supported**. If you save it
  anyway, the app offers nothing from it until it is updated. The message names the version found and the minimum for that service.
- The version is read from the server's status page without asking it to check for updates, so
  adding a server does not make it contact GitHub (Seerr 3.x only; Overseerr and Jellyseerr always do).
- A server **newer** than the version in the third column works as usual, with a notice. A
  development build of Seerr counts as newer.
- Readarr is retired and archived by its authors, who say its metadata
  ["has become unusable"](https://github.com/Readarr/Readarr#readme). Searching and adding need a metadata
  source that works: a stock Readarr asks `https://api.bookinfo.club/v1/`
  ([source](https://github.com/Readarr/Readarr/blob/0b79d300/src/NzbDrone.Common/Cloud/ReadarrCloudRequestBuilder.cs)),
  Bookshelf asks `METADATA_URL`, by default `https://api.bookinfo.pro`
  ([source](https://github.com/pennydreadful/bookshelf/blob/3ac41f7e/docker/Dockerfile)). The address is
  set on the server, not in the app. More:
  [when a book search finds nothing or fails](../wiki/Music-and-books.md#when-a-book-search-finds-nothing-or-fails).
  Other successors than Bookshelf are not claimed. On 2026-12-09 a stock Readarr 0.4.18.2805 pointed at
  `https://api.bookinfo.pro` found authors and books by name, while Bookshelf 0.4.21.182 with its default
  source failed every name search (its own call to Goodreads answered 403) and found them only by id.
- qBittorrent is only read, for download progress, for the list of its torrents (a Torrents screen on its service page), for one torrent's details, files and trackers, for its service page, and for a Status page with its versions and a redacted log. The app changes nothing in it: no pause, no remove, no add, no limit, no category or tag, and no notifications. Both the 4.4 states (`pausedDL`) and the 5.x ones (`stoppedDL`) are read. The requests were run on six versions; the screens were not run on a device or an emulator. A list of more than about 42,000 torrents cannot be read ([#622](https://github.com/arr-client/arr-client/issues/622)).

SABnzbd, NZBGet, Transmission, Deluge and media servers such as Jellyfin and Plex are not supported
as services.

## What has been checked

The [release checks](../release-checks.md) record what was tried on a release build, and what was
not. In short, for the run around v0.1.0-beta.1: it used an emulator (Android 17) with Radarr 7.0.3,
Sonarr 4.0.20 and qBittorrent 5.3.1. Cleartext HTTP, a self-signed certificate (accepting it, and a
changed one) and the local network permission were among what passed. Not checked there: a physical
phone, other Android versions, a publicly trusted or imported-authority certificate on a service,
basic authentication, custom headers, redirects and login pages. Some of those are covered by
automated tests; read the page for the details.

Seven later rounds, on 2026-12-02 to 04 (UTC), checked Sonarr on emulators (Android 16), with real
servers in containers and a throwaway signing key. Each round names its build and its servers in the
[release checks](../release-checks/sonarr-against-real-servers-t082.md#sonarr-against-real-servers-t082). By version:

- **Sonarr 4.0.0.748** (the minimum, a stable build of December 2023):
  - Round 1: connecting; a wrong API key; the series, season and episode screens; monitoring; search,
    refresh and rescan; the library's state labels (missing, unmonitored, unreleased); editing and
    deleting a series; adding a series; the calendar; health and disk space on Home.
  - Round 2: the download queue, manual import, history, blocking and unblocking, removing from the
    queue, interactive search and grab; adding a series with a second root folder and quality
    profile; combined library filters; more time zones; notifications for an import, a failed
    download and a health problem; use behind a reverse proxy with a login page, with a custom header
    and with basic authentication; the subtitles block with Bazarr 1.5.3 (synchronize and delete).
  - Round 3: searching a season interactively; searching a season and an episode automatically, each
    ending in a real download and import of a generated video, with its queue progress, history and
    "Imported" notifications; a library of 500 and of 1500 series; changes made on the server while the
    app showed the series; a restart, a changed API key, and answers that were slow, never finished or
    cut; the update from v0.1.0-beta.1.
  - Round 4 (release build of 78f758e): an episode with a file after a real import, with its series
    name, quality, size and "Delete file" (#196); deleting a series and leaving its screen (#198); the
    library reading "Needs attention" for a finished download that cannot be imported, and
    "Downloading" for a transfer (#206); the history line "Download ignored" (#207); the wording of a
    rejected API key (#208); the absolute numbers of an anime in the episode list, the history of a series, the wanted list, the
    calendar, the queue rows and manual import, and the dates of a daily series on Home, in the wanted
    list, the calendar and the queue rows (#185); search and add,
    monitoring, queue actions, the blocklist, a manual import; notifications for an import and a failed
    download; HTTPS under a sub-path with a self-signed certificate. Two defects found there (the
    snackbar of #187 stayed after Back, [#218](https://github.com/arr-client/arr-client/issues/218);
    an interactive search line read "season 0" for an anime release,
    [#219](https://github.com/arr-client/arr-client/issues/219)) were fixed and passed in round 5.
  - Round 5 (release build of a29d99b): #218 and #219 again, and the numbering in the Activity
    history (absolute numbers of an anime, the day of a daily episode, one row per episode of a
    pack); the season and episode monitoring switches; the anime episode screen and the daily series'
    season list, episode screen and history; the library's filter, sort and states; search, add and
    delete; Home, calendar, wanted and the queue; a manual import; an interactive search with a grab;
    "Mark as failed"; HTTPS with a self-signed certificate behind basic authentication.
  - Round 6 (release build of 767621b, every item read back from the server): refresh, rescan,
    searching automatically for a series, an episode and a season; editing monitoring, quality
    profile, series type and tags (the app has no way to edit a path); deleting a series with neither
    option, with the exclusion only, with the files only and with both; deleting an episode file;
    removing queue entries with the block option; interactive search of an episode and a season, a
    grab and the grab of a rejected release; "Mark as failed"; the blocklist and removing entries from
    it; a manual import; notifications for an import, a failed download and a health problem; a slow
    server, a cut connection, a restarted server and a changed API key, each with Retry; behind a
    proxy: a sign-in page, a custom header, basic authentication, a private authority imported in the
    app and a changed certificate; Bazarr 1.6.2 (the Subtitles block, synchronizing and deleting a
    subtitle, and the reason "All providers are throttled" shown); the add page after a delete (#225);
    the air date in another time zone; the main screens at 200% text and in the dark theme. No defect
    is open on this version.
- **Sonarr 4.0.20.3014:** round 1 only: connecting, also over HTTPS with a self-signed certificate; a
  stopped and a stalled server; a series deleted elsewhere; the screens (in GMT only); the library's
  state labels (including downloading); searching automatically; editing two series at once; deleting
  a series and an episode file; adding a series; the download queue, history, blocklist, manual
  import, interactive search and grab; the wanted list; the calendar; health; the Bazarr subtitles
  block; notifications.
- **Sonarr 5.0.0.3041** (a development build):
  - Round 1: connecting, the library (labels missing, unmonitored and partly downloaded), one series,
    an edit of its type and adding a series.
  - Round 2: the queue, manual import, history, blocklist, interactive search, grab; the season and
    episode screens, monitoring, refresh, rescan, deleting a file and a series; an edit that keeps
    every field it does not change; the calendar, wanted and health; notifications; a saved HTTPS
    service, a changed certificate and a certificate from an imported private authority; the
    subtitles block with Bazarr 1.6.2 (synchronize and delete).
  - Round 3: searching a season and an episode with the same download and import, the queue, and
    deleting an episode file.
  - Round 4 (78f758e): deleting an episode file and a series (#196, #198); the library states
    (#206); "Download ignored" (#207); the wording of a rejected API key on Home, Library, the series
    screen and Services (#208); the absolute numbers of an anime in the episode list and screen, the series history,
    wanted list, calendar and queue rows, and the dates of a daily series in the calendar, queue
    rows, manual import, season list and episode screen (#185); search and add;
    series, season and episode monitoring; queue actions and a manual import.
  - Round 5 (a29d99b): #218 and #219 again, and the numbering in the Activity history (issue #221, PR #223); the
    anime and daily series' history; notifications for an import, a failed download and a health
    problem (a summary for more than five events); Bazarr 1.6.2 linked to this Sonarr, with its
    Subtitles block on a series and an episode (nothing was found: no provider was reachable);
    the blocklist and the removal of an entry; Home with its health error. Open on this version:
    [#226](https://github.com/arr-client/arr-client/issues/226), Bazarr's reason for a failed provider
    search is not shown (low; fixed and seen in round 6).
  - Round 6 (767621b): the same list as for 4.0.0.748, with the grab of a rejected release, the
    manual import (a download held as "import blocked") and the time zone (Pacific/Pago_Pago) done
    on this version. Not run on it in round 6: the text of Bazarr's "Search providers" answer (#226)
    and the trust step after a changed certificate. No defect is open on this version.
  - Round 7 (66ca825, the app code of 767621b), on both versions unless said: bulk edit of two series; removing a queue entry while
    keeping the download client's copy; a health warning that becomes an error, with its
    notifications; libraries of 500 and 1500 series; the update over v0.1.0-beta.1 (data, services,
    profiles and theme kept; 4.0.0.748 only, it does not depend on the server); the trust step after a
    changed certificate and the text of the Bazarr provider search (5.0.0.3041); a proxy's sign-in
    page with a real Sonarr behind it; a plain "waiting to import" entry held by the server while the
    app read it; a locked database; an answer cut after the server did the work; and a screen that
    another client had made stale. Sonarr is verified from this round on.
- **Sonarr 3.0.10.1567** (below the minimum): that the app refuses it as too old, and (round 4) that
  Bazarr's list of linked services does not offer it (#184).
- **qBittorrent 4.4.5:** signing in with a user name and password, and its progress in the queue, in
  rounds 2 to 4.
- **qBittorrent 4.4.3.1, 4.4.5, 5.0.4, 5.1.4, 5.2.0 and 5.3.1** (round 1 of qBittorrent, 2026-12-11 and 12):
  the app's code without its screens, against throwaway servers. See "qBittorrent, round 1" below.

The library's sorting and filters ran on 4.0.20.3014 and 4.0.0.748 together, and again in round 4 on
4.0.0.748 and 5.0.0.3041 together. The queue rows show the numbering of an episode only where the
server sends the episode with the queue, which the app asks for; real servers did so on 4.0.0.748
and 5.0.0.3041 in round 4.

What only a person or a device can check is not claimed, and "verified" for Sonarr means only what the
rounds recorded on an Android 16 emulator: a physical phone and TalkBack, real subtitle providers and
Bazarr's search and download, the update over a release signed with the release key, a second phone
editing the same series, a time zone with a daylight-saving change on an airing day, other Android
versions and the arm64 APK. The [release checks](../release-checks/sonarr-against-real-servers-t082.md#sonarr-what-is-left-for-the-owner)
list them with their reasons.

One round, on 2026-12-04 (UTC), checked Radarr on an emulator (Android 16, a release build of
e73e34e) against real servers in containers, with qBittorrent 4.4.5 and Bazarr 1.6.2. It found no data
loss, crash or wrong write; Radarr stays **partly verified** because much was not run. Open: a movie
whose finished download Radarr will not import reads "Downloading" instead of "Needs attention"
([#235](https://github.com/arr-client/arr-client/issues/235)), and Radarr 7.0.3's own text for one
health check is a key, shown as is ([#242](https://github.com/arr-client/arr-client/issues/242)). Details
and the list of what was not run are in the
[release checks](../release-checks/radarr-against-real-servers.md#radarr-against-real-servers).

- **Radarr 5.6.0.8846** (the minimum): connecting, a wrong key, a wrong address and a wrong service;
  HTTPS with a self-signed certificate and a changed one; a proxy with a sign-in page and one with
  basic authentication and a header; the library's states, filter and sorts; the movie screen with
  and without a file; monitoring, searching automatically, interactive search and the grab of a
  rejected release; editing quality profile, minimum availability and a tag; deleting with each
  combination of files and exclusion; searching by title and TMDb id and adding with the options; the
  queue, a manual import, removing entries, history, "Mark as failed", the blocklist, the wanted
  lists, the calendar, Home; notifications for a failed download and a health problem; Bazarr 1.6.2
  linked to it (the subtitles block, synchronize and delete; no provider was reachable); a paused
  server and a changed API key.
- **Radarr 7.0.3.10918** (the newest stable, the version the app was tested with): connecting, a
  proxy that needs a header; the library and a movie with a file; editing a movie and two at once;
  deleting a movie and a file; adding; interactive search with the custom-format score; the queue,
  a manual import, removing entries with the client's copy kept, history, "Mark as failed", the
  wanted list below the cutoff, the calendar, Home; notifications for an import, a failed download
  and a health problem; a stopped server; 200% text.
- Not run: refresh and rescan of a movie, the calendar's digital and physical releases, libraries of
  hundreds of movies, the dark theme, slow or cut answers, the update over the first beta, versions
  between 5.6 and 7.0, and anything that needs a phone, TalkBack, real indexers or providers.

Two rounds, on 2026-12-07 and 08 (UTC), checked Lidarr 2.0.7.3849 and 3.1.6.5079 against real servers in
containers. The first ran the app's code without its screens. The second did that for the work added since,
and looked at most screens once on an Android 36 emulator against 3.1.6.5079, and a few against
2.0.7.3849, in the light theme at the default text size. Lidarr stays **partly verified**: nothing was run
on a phone, with TalkBack or at 200% text, and several actions were not tried on screen. Three 2.0.7 defects
of the second round ([#448](https://github.com/arr-client/arr-client/issues/448),
[#449](https://github.com/arr-client/arr-client/issues/449) and
[#452](https://github.com/arr-client/arr-client/issues/452)) were fixed afterwards and tested against
recordings, not looked at again on a screen. Work merged after that look (rename and retag preview, album
details and file cards, change of a file's quality and of an album's edition, search on an album add and the
later fixes) was **not run on the emulator**; the
[release checks](../release-checks/lidarr-against-real-servers.md#after-round-2-merged-without-an-emulator-run) say which of its requests
were tried on a real server. The
[release checks](../release-checks/lidarr-against-real-servers.md#round-2-the-lidarr-work-merged-since-round-1-and-a-first-look-at-the-screens)
list what ran in round 2, the defects it found and what did not run.

A third round, on 2026-12-10 (UTC), ran the app's code without its screens against **both versions again**, over the whole of `main` at that time, with a fake
indexer and qBittorrent: the connection and its failures, the library, the artist and album reads, lookup and add with each monitor option, import of an
existing folder, monitoring and edits, commands, interactive search and grab, the queue, history, blocklist, a manual import, Wanted, the calendar, rename,
retag, edition and quality, deletes, and the system reads. Everything read and wrote as designed except two findings:
[#593](https://github.com/arr-client/arr-client/issues/593), where a manual import over files whose names were taken deleted the old files and
imported nothing, on 2.0.7.3849 and (reproduced afterwards) on 3.1.6.5079; the app warns before and reports after, and does not prevent it, and [#594](https://github.com/arr-client/arr-client/issues/594), where an artist set to None stayed unmonitored after a later monitor option (fixed in v0.9.0-beta.1: a monitor option other than None also monitors the artist, as recorded on both versions).
Of the 2.0 line only **2.0.7.3849** was run, so on 2026-12-11 the minimum was raised from 2.0 to **2.0.7** (the app refuses 2.0.0 to 2.0.6, which were never run). Lidarr 2.0.7.3849 could not sign in to
qBittorrent 5.3.1 (the only 5.x tried); 4.4.5 worked with it. The [release
checks](../release-checks/lidarr-against-real-servers.md#round-3-the-whole-lidarr-module-on-main-against-both-versions) have the results, and the device checklist is
[there too](../release-checks/lidarr-screens-device-checklist.md#lidarr-screens-device-checklist), every box empty.

## qBittorrent, round 1

One round, on 2026-12-11 and 12 (UTC), ran the app's code for qBittorrent without its screens against six real servers: **4.4.3.1, 4.4.5, 5.0.4, 5.1.4, 5.2.0 and 5.3.1**
(the minimum is 4.4; 5.3.1 is the tested version). It found no wrong answer and no data lost, and one limit: a list of more than about 42,000 torrents
is too large to read ([#622](https://github.com/arr-client/arr-client/issues/622)). It ran the failure classes (a wrong password, a closed port, a web
page, a wrong sub-path, a refused host name, a banned address), the sign-in of each version (cookie `SID` before 5.2 and `QBT_SID_<port>` from 5.2) and a
restart of the server, the torrent list with `sync/maindata`, the details, files and trackers of a torrent, the connection and health, and the API key of
5.3.1. **5.x says Stopped where 4.4 says Paused**, and both are counted together. **Free disk space is only sent by 5.3.1**; before it the app shows none.
A very large list is slow on 4.4: with 20,000 torrents the app measured 2.7 to 3.3 seconds for an answer with nothing changed.
Which of your other services can sign in to which qBittorrent (tried with the "Test" of a download client): Sonarr 4.0.20.3014, Sonarr 5.0.0.3041,
Radarr 7.0.3.10918 and Lidarr 3.1.6.5079 can sign in to 4.4.5 and 5.3.1; **Readarr 0.4.18.2805 cannot sign in to 5.3.1** (4.4.5 works); Lidarr 2.0.7.3849
and Sonarr 4.0.0.748 cannot sign in to 5.3.1 either (4.4.5 works). Not run: any screen on a phone or emulator, a real download, HTTPS, basic authentication,
a reverse proxy, other versions. qBittorrent stays **partly verified**; the [release checks](../release-checks/qbittorrent-against-real-servers.md#qbittorrent-against-real-servers) have the
results and the device checklist is [there too](../release-checks/qbittorrent-screens-device-checklist.md#qbittorrent-screens-device-checklist), every box empty.

## How Sonarr series are numbered

Sonarr names an episode by its season and episode, and some series by more:

- A series of type **anime** has an absolute number for each episode, which releases and fans use
  (the 105th episode). The app shows it after the season and episode, as in "Season 1, episode 13
  · absolute 1", and as "S01E13 · absolute 1" in lists of wanted episodes. It is on the episode and
  season screens, in the history of a series, in the wanted list, in manual import, in the
  calendar, on the rows of the download queue, where it stands above the state of the entry, and on the rows of the History tab of Activity, where it stands above the release's name. In an interactive search, a release that Sonarr parsed to absolute numbers says so
  ("Numbered season 1, episodes 5, 6, absolute 105, 106"; a release that names only absolute numbers says "Absolute episode 2" or "Absolute episodes 1-3"). The two numberings can differ: in
  Cowboy Bebop, season 1 episode 13 is absolute 1.
- A series of type **daily** is named by the day each episode aired, as Sonarr's own screens do.
  The app puts the date first and keeps the season and episode after it.
- Any other series is shown as before, by season and episode.
- A queue row keeps the release's name as its title. The line with the numbering is there only
  when the server sends the episode with the queue, which the app asks for; a server that does not
  leaves the row with the release's name alone. Sonarr 4.0.0.748 and 5.0.0.3041 do send it (read from
  the servers and seen on screen in round 4).
- A row of the Activity history is the same: the release's name stays, and the line with the
  numbering is there only when the server sends the episode with the history, which the app asks
  for on that screen alone. An event without an episode keeps the release's name alone. Seen on
  screen in round 5 on both versions.
- A daily episode's day is the day where the network is, so it can differ from the day of the same
  airing in your time zone, which the calendar uses. The screens that show the day do not also show
  the airing's own date.

These come from what Sonarr sends with the episodes, so the app asks for nothing more. The numbers
that a scene uses and that differ from the above are not shown.
