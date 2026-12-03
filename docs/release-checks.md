# Release checks

Checks run on a release build before it is published. Each says what was verified and what was not.
The commands to repeat them are under [How to run them](#how-to-run-them).

## Pre-release gate (T081), v0.1.0-beta.1

Verdict: **no blocking finding**. Two defects found and fixed; the smaller findings and the gaps are
listed below.

### What was tested

Release builds with R8, signed with a throwaway key, on an emulator (Android 17, API 37,
`google_apis` x86_64, TalkBack 17.0), against throwaway Radarr 7.0.3, Sonarr 4.0.20 and qBittorrent
5.3.1 from `tool/devstack/`.

| Run | Commit | Date | What |
|---|---|---|---|
| A | 4801e13 | 2026-11-26 to 30 | The full pass, much of it driven by hand: connection, stories 2 to 4, secrets, backups, traffic, 200% text, TalkBack |
| A | ed8d16c with this change's fixes, as each was made | 2026-11-30 | Only: update over the 4801e13 build, secret, backup and traffic audit, TalkBack on the queue and a movie, three-button navigation, changed certificate, revoked permission, one double tap |
| B | 42ff457 with both fixes | 2026-11-30 | Build and tests, the scripted checks (connection, 200% text, TalkBack, secrets, backups, traffic), and by hand an address typed without a scheme, artwork turned off and the diagnostic log |

"A" in the tables below stands for either commit of run A.

The commit that gets tagged is the one that counts. **Re-run run B on it** if anything under
`apps/`, `packages/` or the Android build differs from 42ff457 with this change's two fixes. The
APK of the release workflow is signed with the release key and split by ABI; what was run here is
neither that key nor the arm64 APK.

### Results

The letters say which run checked it.

| Check | Result |
|---|---|
| Release build starts, R8 on, SQLite compiled from source | Pass (A, B) |
| Radarr over cleartext HTTP; qBittorrent over HTTP with user name and password | Pass (A, B) |
| Sonarr over HTTPS under a sub-path, self-signed: refused, then accepted | Pass (A, B) |
| The fingerprint shown is the server's own | Pass (A) |
| The accepted certificate is replaced: refused, shown old and new, accepted, connects | Pass (A) |
| Local network permission: explained, asked, granted | Pass (A, B) |
| Local network permission revoked: each service says so | Pass (A); the message took about a minute to appear |
| Saved sign-ins and the accepted certificate survive a restart and an update over the same key | Pass (A) |
| Story 2: libraries, movie and series details, saved data with its age while Radarr is stopped | Pass (A) |
| Story 3: search both services, add a movie, the server has it with the chosen options | Pass (A); adding a series is not verified |
| Story 4: queue with qBittorrent's progress, details, history, mark failed, blocklist and its removal, remove from queue with blocklist | Pass (A) |
| Secrets: logcat (all buffers) | Pass (A, B): none, apart from adbd logging what the test typed |
| Secrets: every file of the app (plain, base64, hex, UTF-16) | Pass (A, B): none |
| Secrets: diagnostic log and what its share button hands on | Pass (A, B): no key or address; that no password shows was checked in A only |
| Backups: cloud backup and device transfer through the local test transport | Pass (A, B): nothing of the app is stored |
| Traffic: only configured hosts and public artwork hosts | Pass (A, B) |
| Traffic: each secret only to its own instance | Pass (A, B) for cleartext; see the limits below |
| Traffic: with third-party artwork off, no public host | Pass (A, B) |
| 200% text, the screens of stories 1 to 4 that were walked | Pass (A, B): everything reachable by scrolling; findings below. Not every screen, see "Not verified" |
| TalkBack, the same screens: names, roles, states, reading order | Pass after the first fix below (A, B); findings below. Not every screen |

Run B results are in [the table of run B](#run-b).

Traffic, from the app's own packets: the three configured addresses (`10.0.2.2` on their ports),
public artwork hosts over TLS (`image.tmdb.org` in both runs, `artworks.thetvdb.com` in run A), and
IPv6 connection attempts to the former's CDN. No UDP.

The manifest of run A's first APK has `INTERNET`, `ACCESS_LOCAL_NETWORK`, `ACCESS_NETWORK_STATE` and
AndroidX's permission of the app's own for its receivers. `allowBackup` is left on, and both rule
files exclude every domain.

The transport reports "rejected" for the app. This is taken to mean that there was nothing to send,
as every domain is excluded; other packages on the same emulator backed up successfully (tried once,
in run A).

The recorded runs of `audit.py` printed megabytes of logcat, the app's files and the backup
manager's result, so they did look at something. The scripts have since been made to fail where they
cannot look (an adb error, no root, nothing to read, a backup that did not run). Those versions were
tried against a stand-in `adb` only, **not on a device**.

### Fixed here

1. A queue row, and the queue block on a movie, were announced by TalkBack as a "Progress bar"
   starting with "0%", not as a button, on Home, Activity and the movie page. Heard fixed on the
   queue and the movie page in run A, and on Home as well in run B.
2. On the page of a search result that every service already has, the last line lay behind the
   three-button navigation bar and could not be scrolled into view. Seen fixed on the emulator in
   run A; run B did not repeat it.

### Found and not fixed (none blocks a beta)

- The queue block on a movie reads its heading "In the queue" as part of the row ("button,
  heading").
- Some section titles are announced with "Heading" and others, such as those of Home and "Details",
  are not. Moving by headings was not tried.
- The choices of the add sheet announce their value only ("Radarr, button"); the label is the item
  before.
- On the add form after a refused certificate, a swipe through with TalkBack read three items up
  to three times in run B while the page scrolled. All items were reached. The cause was not found.
- At 200% the labels of the bottom bar and the text of the search field grow less than the rest, and
  the hint "Filter by title" is cut off.
- At 200% the confirmation dialogs scroll in a small area; the buttons stay visible.
- After the local network permission is revoked, services show "Testing the connection" for about a
  minute before they say why they fail.

### Not verified

- A physical phone, the arm64 and armeabi-v7a APKs, and the release build on any Android version
  but 17 (the minimum is 8.0).
- HTTPS with a publicly trusted certificate to a configured service (public artwork hosts do work),
  and an imported private certificate authority.
- On the release build: basic authentication, custom headers, redirects, the HTML login page and
  most other failure messages, several profiles, disabling and removing services.
  `integration_test/connect_test.dart` and the unit tests cover them. CI runs the integration test
  on a debug build on Android 15, not on the release build.
- **Adding a series**, in either run. Its add page and add sheet (series type, season folders,
  monitoring) were never opened, at any text size or with TalkBack, and no series was added through
  the app: the test series was put there through Sonarr's API. `walk.py` (`search_add`) opens a
  movie only.
- Screens of stories 1 to 4 that were not opened at 200% or with TalkBack, besides those: season and
  episodes, the series tab of the search results, profiles, the unfolded "Advanced" part of the
  service form, the changed certificate, licences. Season and episodes were not opened at all.
- Applying a filter, a sort or the text filter to a library: their controls were only opened.
- Story 4: manual import, "grab now" and bulk removal, as the dev stack produces no stuck, delayed
  or several downloads. `integration_test/activity_test.dart` covers them against fake servers, in a
  debug build; they have not been run on the release build or against a real Radarr or Sonarr.
- TLS traffic was not decrypted. That no credential goes to a public artwork host, or through a
  redirect, rests on the automated tests (`packages/core/test/artwork/`,
  `packages/core/test/network/redirect_test.dart`).
- DNS lookups, which Android's resolver makes, are not attributed to the app.
- A real cloud backup or device-to-device transfer; setup export (no screen yet).
- TalkBack: controls were activated by direct taps; double-tap activation was tried once.
  Announcements of changes (live regions) were not checked, nor Switch Access or a keyboard.
- Screens outside stories 1 to 4 (calendar, wanted, releases, editing, Prowlarr, Bazarr, Seerr).

### Run B

| Check on 42ff457 with the two fixes | Result |
|---|---|
| `flutter analyze`, the app's 599 tests, signed split release build, SQLite from source | Pass |
| `connect.py`: HTTP, self-signed accept, qBittorrent, local network prompt | Pass |
| An address typed without a scheme is tried as `https://`, and the failure says so | Pass |
| `walk.py` at 200%: all flows | Pass; the audit's "small" lines are controls cut off by scrolling |
| `walk.py --talkback`: all flows; queue rows are buttons | Pass |
| `audit.py device`: logcat, app files, both backup kinds | Pass |
| `audit.py traffic`: configured addresses and `image.tmdb.org` only; none public with artwork off | Pass |
| Diagnostic log shared after a failed test: no key or address | Pass |

Changes merged during the gate that run B did **not** exercise: following artwork redirects to other
hosts (no host redirected), accepting a publicly valid certificate despite a pin (needs such a
certificate), and the Bazarr, Seerr and Readarr work (outside stories 1 to 4).

Nor did run B repeat these from run A: the actions of stories 2 to 4 (adding, marking failed,
removing, saved data), the changed certificate, the revoked permission, the update and the
three-button check.

## Sonarr against real servers (T082)

Verdict: **no data loss, no crash, no wrong write found**. One wrong label, one test gap and four
smaller findings ([#183](https://github.com/arr-client/arr-client/issues/183) to
[#188](https://github.com/arr-client/arr-client/issues/188)). Sonarr is **partly** verified, see
[the matrix](verification-matrix.md) and "Not run" below.

### What was run

A release build (R8, signed with a throwaway key, x86_64 only, `flutter build apk --release`) of
ecf754a on an Android 16 emulator (`google_apis`, Pixel 6), driven through `adb` and the
accessibility tree (`tool/release_gate/ui.py`), on 2026-12-02 and 03. The servers were throwaway
containers from the dev stack's compose file (Sonarr 4.0.20.3014, Bazarr 1.6.2, qBittorrent 5.3.1,
the HTTPS proxy) and, beside them, Sonarr 4.0.0.748 (`lscr.io/linuxserver/sonarr:4.0.0.748-ls221`,
a stable build of December 2023; 4.0.0.741 and develop builds of 4.0.0 are older and were not tried), Sonarr 3.0.10.1567 (`3.0.10.1567-ls218`) and
Sonarr 5.0.0.3041 (`develop-5.0.0.3041-ls213`). The series are real public ones with their metadata
from Sonarr's own source, with no media: Pioneer One (standard), Cowboy Bebop (anime), The Daily
Show (daily), Andor (a season 0 with 23 specials), Singel, Last Week Tonight, Firefly and Breaking
Bad. Two ways to make what the stack cannot make by itself:

- **Queue, history, blocklist**: `release/push` of a made-up magnet link to a Sonarr with qBittorrent
  as its download client (as `tool/release_gate/seed.py` does for Radarr).
- **Import blocked, manual import**: a 2 MiB file of random bytes in the shared downloads folder, a
  hand-made torrent of it added to qBittorrent with category `sonarr` (it seeds at once), and the
  same hash pushed as a release. Sonarr then holds a finished download it cannot import by itself.
- **Interactive search, grab**: a 40-line fake Torznab indexer on the host answering with five made-up
  releases (written for this run, not kept).

### Results

Dates in this record are UTC: the containers ran with `TZ=Etc/UTC` and the emulator was in GMT (it was set to America/Los_Angeles only for the air date check). The runs took place from about 22:59 on 2026-12-02 to about 00:35 on 2026-12-03.

The per-row version split below rests on the verifier's run notes, which are not kept in the repository; only what is quoted in this section and in issues #183 to #188 is. A reader who needs more should repeat the check.

Versions: **4.0.20** is Sonarr 4.0.20.3014, **4.0.0** is 4.0.0.748, **3.0.10** is 3.0.10.1567 and
**5.0** is 5.0.0.3041. Where a check names two versions, it ran on both, usually in one session with
both services added.

| Story | Check | Versions | Result |
|---|---|---|---|
| 1 | Connect over cleartext HTTP | 4.0.20, 4.0.0, 5.0 | Pass; 5.0 says "newer than the ones the app was tested with" |
| 1 | HTTPS under a sub-path with the stack's self-signed certificate: refused, reviewed, trusted, connected | 4.0.20 | Pass; not saved, so the saved HTTPS service and a changed certificate were not repeated |
| 1 | Wrong API key (the key renewed on a server with authentication on) | 4.0.0 | Pass: "API key rejected", the app stops trying, Home and Library say so with the saved data; correcting the key recovers |
| 1 | Server stopped; server stalled (container paused) | 4.0.20 | Pass: saved data with its age, "The server did not answer", actions disabled, the stall ends after about 30 s |
| 1 | Version below the minimum | 3.0.10 | Pass: "not supported", can be saved anyway, is not offered when adding. It is offered in the Bazarr link chooser ([#184](https://github.com/arr-client/arr-client/issues/184)) |
| 2 | Library grid and list; sort by title, date added, year and size, each both ways; every state filter, monitored or not, quality profile and tag one at a time; text filter; one service chip | 4.0.20, 4.0.0 (as two services in one library) | Pass; the orders were compared with the server's data; the counts of the filters were checked for consistency (monitored plus not monitored is the whole library), not row by row |
| 2 | Library state labels, as seen: **4.0.20**: Downloading (series with a queue entry), Missing, Unmonitored, Unreleased; **4.0.0**: Missing, Unmonitored, Unreleased (after all episodes were unmonitored); **5.0**: Missing, Unmonitored, Partly downloaded (files came from the shared media folder, not from a download). "Downloaded" was not seen on any version | 4.0.20, 4.0.0, 5.0 (as listed) | One wrong label: [#183](https://github.com/arr-client/arr-client/issues/183) |
| 2 | Series, season (including season 0 "Specials") and episode screens; air dates in GMT and in America/Los_Angeles | 4.0.0 (screens, both zones); 4.0.20 (screens, GMT); 5.0 (series screen only) | Pass; the date follows `airDateUtc` in the device's zone, as the calendar does, so it can be a day before Sonarr's `airDate` in the west |
| 2 | Series, season and episode monitoring switches, each read back from the server | 4.0.0 (all three); 4.0.20 (the Specials season) | Pass |
| 2 | Search automatically (series), refresh, rescan | 4.0.0 (all three); 4.0.20 (search automatically) | Pass: `SeriesSearch`, `RefreshSeries`, `RescanSeries` and their status shown |
| 2 | Edit one series (series type, season folders, tag) | 4.0.0; 5.0 (series type only) | Pass |
| 2 | Edit two series at once (monitoring, add a tag) | 4.0.20 | Pass |
| 2 | Delete a series with every combination of files and exclusion | 4.0.20 (files only); 4.0.0 (exclusion only, both, neither) | Pass; the folder and the exclusion list were read back. Exclusion only: the files stayed, as chosen |
| 2 | Delete an episode file | 4.0.20 | Pass |
| 2 | A series deleted elsewhere, then a switch tapped | 4.0.20 | Pass: "no longer exists" ([#187](https://github.com/arr-client/arr-client/issues/187): the snackbar stays) |
| 2 | Saved data with its age while the server is down | 4.0.20 | Pass |
| 3 | Search, open, add: monitor "all" and "none"; series type standard and daily; search now on (`MissingEpisodeSearch` seen on the server) | 4.0.0 | Pass, each read back |
| 3 | Search, open, add: monitor "pilot"; series type anime; season folders off; search now off; a tag | 4.0.20 | Pass, each read back. The other eight monitor values, a second root folder or quality profile were not used (the stack has one of each); the server's effect of all 14 monitor values was read with `seasonpass` on 4.0.20 and 4.0.0 |
| 3 | Add with the sheet's preselected options | 5.0 | Pass; the server has the series with 14 of 20 episodes monitored |
| 3 | A title that exists on one of two services | 4.0.20 has it, 4.0.0 does not | Pass: "Already added" for that one, add offered for the other |
| 4 | Queue, queue entry, remove with "block" (one and two together), remove from the blocklist (one and two together), mark failed, history | 4.0.20 | Pass |
| 4 | Import blocked, manual import of a file with a match, reload | 4.0.20 | Pass: imported file, "downloaded" state and history event |
| 4 | Interactive search with five releases, rejections shown, grab, grab of a rejected release after the warning | 4.0.20 | Pass; a season pack grabbed as six history rows, as Sonarr has it |
| 4 | Wanted (missing) | 4.0.20 | Pass |
| 4 | Calendar (agenda, month, downloaded), Home | 4.0.20, 4.0.0 | Pass |
| 4 | Search for one episode from the wanted list | 4.0.20 | Pass: `EpisodeSearch` |
| 4 | Health (3 messages from 4.0.20, 2 from 4.0.0) and disk space on Home | 4.0.20, 4.0.0 | Pass |
| 10 | Bazarr 1.6.2 linked to Sonarr in the app: the subtitles block on a series and an episode | 4.0.20 | Pass for what is shown ("No subtitles are missing"): Bazarr was synced with Sonarr and found nothing to download; no subtitle was searched for, downloaded or deleted |
| 10 | Notifications, Sonarr events | 4.0.20 | Pass: "Imported" and "Download needs attention" arrived at the first 15 minute check after a manual import and a grab marked failed (through Sonarr's API, not the app) |

### What ran on 5.0.0.3041, and nothing else

1. Added the service: the test said "Connected to Sonarr 5.0.0.3041" with the newer-version note.
2. Library: its series listed with their states (one showed files from the shared media folder).
3. One series screen, with its seasons and history.
4. An edit of one series' type to daily, read back from the server.
5. Adding one series with the preselected options, read back from the server.

Not run there: season and episode screens, monitoring switches, refresh, rescan, search, delete,
queue, history, blocklist, manual import, interactive search, grab, calendar, wanted, health,
notifications, subtitles, and any failure case.

### Where the real servers differ from the fakes and fixtures

- The fixtures are all from 4.0.20.3014 ([#186](https://github.com/arr-client/arr-client/issues/186)).
  4.0.0.748 has no `tmdbId`, `previousAiring` or `minUpgradeFormatScore`; 5.0.0.3041 adds
  `seasonTypes`, `translations`, `language` and more. The app read both.
- The fake Sonarrs (`integration_test/support/fake_manage.dart`, `fake_services.dart`) have standard
  series only, with the seasons 1 and 2, no season 0, no anime or daily type, no absolute
  episode numbers and no series statistics. Real data has all of them; the only one that led to a
  finding is [#185](https://github.com/arr-client/arr-client/issues/185) (absolute numbers are not
  shown).
- Real Sonarr answers `DELETE series/{id}`, `seasonpass` and `episode?episodeIds=` of an id it does
  not have with 500 and "Expected query to return 1 rows but returned 0", but `GET series/{id}`
  with 404 and `episode/monitor`, `episodefile`, `queue` and `history/failed` with 404. The app's
  classification matches (read on 4.0.0.748, 4.0.20 and 5.0).
- Real `queue` has `size` 0 and `sizeleft` 0 for a download still fetching its metadata, and
  `errorMessage` set on a healthy one ("qBittorrent is downloading metadata"); the app shows it as
  "Queued", with the server's text under "Reasons given by the server".
- `POST series` with only a `tvdbId` is accepted by real Sonarr, which fills in the rest.
- Real `GET history` takes `page=0` and `pageSize` of 100000 without complaint.
- Sonarr 4.0.0.748 is refused by qBittorrent 5.3.1 as a download client
  ([#188](https://github.com/arr-client/arr-client/issues/188)).

### Not run

- On 4.0.0.748 and 5.0.0.3041: queue, history, blocklist, manual import, interactive search, grab,
  notifications (4.0.0.748: see #188; 5.0: not tried). On 5.0.0.3041 also: season and episode
  screens, delete, monitoring switches, refresh and rescan, calendar, wanted, health.
- A download that actually downloads or imports a real video: the stack has no indexer, and the
  imported file was random bytes, which Sonarr took after the override the app showed.
- Several of Sonarr's other settings of an add (a second root folder, a second quality profile, tags
  by their choice), filters combined, a library of hundreds of series, language profiles of Sonarr 3.
- Notifications for health problems; notifications on 4.0.0.748 or 5.0; the background check's
  timing beyond the first one (15 minutes after the switch was turned on).
- Subtitles: search, download, delete and synchronize through Bazarr, and Bazarr 1.5 (the minimum
  of its own row); the stack runs 1.6.2.
- A Sonarr behind a real reverse proxy with its own sign-in, basic authentication, custom headers,
  an HTTPS service that was saved, an expired or changed certificate, and a publicly trusted one.
- A physical device, other Android versions than 16 (the earlier gate used 17), the arm64 APK, and
  200% text or TalkBack on the screens named in "Not verified" above (season, episodes, add sheet).
- Time zones other than GMT and America/Los_Angeles, and a daily series' date as a person reads it.
- Concurrent edits (two phones), and Sonarr under load or with a database that is being locked.

Round 3, below, ran part of this list; its own "Not run" says what is still open.

## Sonarr, round 3: searches, a real download, scale, failures, update

Verdict: **no data loss, no crash, no write of a field the user did not change**. One real defect
that was already open ([#196](https://github.com/arr-client/arr-client/issues/196), confirmed again
after a real import) and four smaller findings: [#206](https://github.com/arr-client/arr-client/issues/206)
(a series with finished queue entries that cannot be imported reads "Downloading"),
[#207](https://github.com/arr-client/arr-client/issues/207) (history event "download ignored" reads
"Other event"), [#208](https://github.com/arr-client/arr-client/issues/208) (wording of a rejected
API key) and [#209](https://github.com/arr-client/arr-client/issues/209) (name of the Filters button
with a filter on). Status when this was written: #196 has a fix in open
[PR #200](https://github.com/arr-client/arr-client/pull/200); #206 to #209 are open, with no pull
request yet. Sonarr stays **partly verified**: see "Not run in round 3".

### What was run

On 2026-12-03 (UTC), a release build (R8, throwaway signing key, x86_64) of commit a0026bb, built
with `--build-name=0.1.0-beta.2 --build-number=10002` so that it could be installed over the
v0.1.0-beta.1 release, on an Android 16 emulator (`google_apis`, Pixel 6, software graphics),
driven through `adb` and the accessibility tree (`tool/release_gate/ui.py`). The servers were
throwaway podman containers: Sonarr 4.0.0.748 (`4.0.0.748-ls221`), Sonarr 5.0.0.3041
(`develop-5.0.0.3041-ls213`) and qBittorrent 4.4.5 (`4.4.5-r3-ls230`, the `qbittorrent-4` profile's
image, started by hand so that its web port inside and outside the container is the same, which
qBittorrent 4.4's host-header check needs). The host was busy with other work (load average above
100 on 32 cores) and the emulator draws in software, so **times are for comparing runs made in one
session, not for a phone**. Everything was dummy data:

- **Indexer**: a small fake Torznab server on the host (not kept) answering season and episode
  searches of one series, Pioneer One (public metadata from Sonarr's own source), with a made-up
  release for each.
- **Download**: the release is a real `.torrent` the fake server makes, with a web seed on the same
  server, so qBittorrent really downloads it (throttled, so progress is visible) with no peers or
  tracker. The file is an 11 minute test video made by ffmpeg's `testsrc` and `sine` (3.4 MiB, so not
  a sample for Sonarr); Sonarr's minimum quality sizes were set to 0 for it. A season search returns
  a pack with the files of episodes 1 and 2, an episode search one file.
- **Scale**: a third Sonarr 4.0.0.748 whose database got 500, then 1500 generated series (10 episodes
  each, mixed monitoring, types, years and dates added, no files) written into its SQLite file while
  it was stopped. Adding them through the API needs a lookup at Sonarr's metadata source for every
  series, which a fake cannot stand in for without changing Sonarr's trust of certificates, so this
  was not done. The posters all pointed to one public image.
- **Slow server**: a 60-line TCP proxy in front of Sonarr 4.0.0.748 that delays every chunk of the
  answer by a set time, or cuts the connection after half of the first chunk (so a "10 s delay"
  costs 10 s per chunk of an answer, and a refresh of the library took about 22 s to finish).

### Results

Versions: **4.0.0** is Sonarr 4.0.0.748, **5.0** is Sonarr 5.0.0.3041, **qB 4.4.5** is qBittorrent
4.4.5.

| Story | Check | Versions | Result |
|---|---|---|---|
| 4 | Interactive search of a season: the pack is listed with indexer, size, age, quality, seeders; not grabbed | 4.0.0 | Pass |
| 4 | Search automatically, a season: the server searched `season=1`, grabbed the pack; the status shows "running", then "finished" | 4.0.0, 5.0 | Pass; 5.0 adds the server's "Season search completed. 1 reports downloaded." |
| 4 | Search automatically, one episode: `season=1&ep=3` (4.0.0) and `ep=4` (5.0) searched, one release grabbed | 4.0.0, 5.0 | Pass |
| 4 | Queue while downloading: the server's percentage, and qBittorrent's own ("56% - Downloading, 138 KiB/s, under 1 min") | 4.0.0 with qB 4.4.5 | Pass; the two differ because Sonarr polls the client once a minute. A pack is six rows, one per episode, as Sonarr has it |
| 4 | Completed download: imported by Sonarr; files on disk, the history rows "Grabbed" and "Imported" on the episode | 4.0.0, 5.0 | Pass. The rest of a pack with two files for six episodes stays in the queue ("Waiting to import" on 4.0.0, "Import blocked" on 5.0), as Sonarr has it ([#206](https://github.com/arr-client/arr-client/issues/206)) |
| 2 | Library state of the series: "Downloading" while queued, "Downloaded" once two files were imported and the other four episodes were unmonitored (series screen "6.8 MiB on disk", season "2 of 2"); the same series reads "Partly downloaded" on 5.0 with files for some episodes | 4.0.0, 5.0 | Pass; this is the first "Downloaded" seen on a real server |
| 4 | Remove the finished queue entries, without the client's data | 4.0.0, 5.0 | Pass, through Sonarr's API; the history shows the records Sonarr writes as `downloadIgnored`, which the app labels "Other event" ([#207](https://github.com/arr-client/arr-client/issues/207)) |
| 2 | Delete an episode file | 5.0 | Pass: the dialog names the path; the file and its record were gone on the server |
| 2 | Delete an episode file | 4.0.0 | **Cannot be reached**: after a real import the episode says "Downloaded" but "File: No file" and offers no delete, which is [#196](https://github.com/arr-client/arr-client/issues/196) (open, fix in [PR #200](https://github.com/arr-client/arr-client/pull/200)) |
| 10 | Notifications, "Item imported", switched on after the update: three notifications "Imported" for the three episodes imported by Sonarr, at the first check (about 15 minutes after the app was last started) | 4.0.0 | Pass. The check did run while the app was in use |
| 6 | Concurrent edit, the series screen not refreshed: tags, season folders and monitored set on the server meanwhile; the edit sheet opened after that showed them; saving a new series type kept them | 4.0.0 | Pass |
| 6 | Concurrent edit: the monitored switch tapped on a stale screen after the server changed season folders and tags | 4.0.0 | Pass: the app reads the record again before it writes, changes the fields it was asked to, and leaves the others (tags 1 and season folders true stayed) |
| 6 | Sonarr restarted with the series screen open | 4.0.0 | Pass: saved data, "The server did not answer" with Retry; after the restart Retry loaded the series |
| 6 | The server's API key changed (`config.xml`, restart) | 4.0.0 | Pass for behaviour: Services says "API key rejected - The app has stopped trying it"; editing the service with the new key, testing and saving connected again. The wording on Home, Library and the series screen differs ([#208](https://github.com/arr-client/arr-client/issues/208)) |
| 5 | Answers delayed 10 s per chunk: library refresh, series screen | 4.0.0 (through the proxy) | Pass: "Refreshing" for about 22 s and then the list; the series screen shows saved data and "Loading" for about 21 s and then the fresh data. No hung spinner |
| 5 | Answers delayed 30 s per chunk | 4.0.0 (through the proxy) | Pass: after about 32 s the service's row says "Saved data from 2 minutes ago - The server did not answer. Check that it is running and that this device can reach its address" with Retry, while the other services' series stayed listed; Retry with the proxy passing again loaded the list |
| 5 | Connection cut during the answer | 4.0.0 (through the proxy) | Pass: the same message as above, no hang, no crash |
| 7 | Update: the v0.1.0-beta.1 x86_64 APK (checksum checked against the release's `SHA256SUMS`, then signed again with the throwaway key, because the release key is not available) installed, set up with a Sonarr 4.0.0.748 service, a qBittorrent 4.4.5 service with user name and password, a second profile and the dark theme; then the build of a0026bb installed over it | beta.1 to a0026bb | Pass: the database file is byte for byte the same (same checksum before and after), both services show "Connected" without being entered again (including the qBittorrent password), both profiles and the dark theme are kept |
| 7 | Notification state across the update | beta.1 to a0026bb | **Not testable**: v0.1.0-beta.1 has no Notifications screen, so there is no state to carry. After the update the screen exists, all switches off, and asked for the permission when the first was turned on |
| 3 | 500 series on one service: first library load, scroll, text filter, sort by year, date added and title, a state filter | 4.0.0 | Pass: app start (`am start -W`) 1.3 s; library list on the screen about 5.5 s after the tap (each poll of the accessibility tree costs about 4 s here); memory (PSS) 122 to 124 MB; text filter result by the first poll (2.3 s); sort and filter results each by the first poll (under about 4 s) |
| 3 | 1500 series: the same, also with the cache cleared, and the Home screen | 4.0.0 | Pass: `GET series` is 4.0 MB and took 0.8 to 1.2 s on the server; app start 3.1 to 3.7 s, library list about 8 to 9 s after the tap (with and without the cache); memory 135 to 139 MB after loading, 127 MB after scrolling; Home lists the next releases ("713 more not shown") and the downloads of the day |
| 3 | Smoothness of scrolling: frames of the app's surface from SurfaceFlinger (`--timestats`; `dumpsys gfxinfo` counts none for Flutter) | 4.0.0 | See the note below: 31 frames/s (p90 33 ms between frames) with 500 series, 15 to 17 frames/s (p90 78 to 90 ms) with 1500, and 11 to 15 frames/s (p90 70 to 74 ms) with the same 1500 filtered to about 110 titles, measured in the same minutes. No dropped frames counted |

Smoothness: the 500 series run was made earlier, when the host was less busy. The filtered 1500
run, made together with the unfiltered one, is as slow as it, so the drop is the host's load, not
the number of titles: the list scrolls as slowly with 110 titles as with 1500. What the check can
say is that scrolling does not get slower with more series; it cannot say how smooth it is on a
phone.

### Not run in round 3

- **On a person or a device**: a physical phone, TalkBack, other Android versions than 16, the arm64
  APK, 200% text on the screens of this round. Real subtitle providers and Bazarr (no subtitle was
  searched for, downloaded or deleted).
- **Update**: the real release key (the APK of beta.1 was signed again, so that the signature
  match was tested, not the signature itself), and notification state across an update (beta.1 has
  none).
- **Searches**: interactive search of a season on 5.0 and of an episode on either version; a grab
  from interactive search; automatic searches over a real indexer (the indexer was the fake one) and
  the timing of rate limits.
- **Download**: peers and trackers (a web seed was used), a download that stalls, fails or is
  paused in qBittorrent, notifications for "Download failed or needs attention" and for health
  (the queue entries that needed attention were removed before the first check; 5.0's service had
  no notification switched on).
- **Scale**: adding hundreds of series through the app or the API; libraries with files; several
  services each with hundreds of series; a phone's real frame times (see the note above).
- **Failures**: a connection that is accepted and never answered; an action whose answer is cut
  after the server did the work (the app's "outcome unknown" path); automatic recovery without a tap
  on Retry after a restart; a database that is locked on the server.
- Concurrent edits from two phones; the other fields of a series that the app does not show
  (Sonarr 4.0.0.748 did not store `useSceneNumbering` or `monitorNewItems` from a plain `PUT`, so a
  check of those said nothing about the app).
- Everything in "Not run" of the earlier round that this one does not name.

## How to run them

On NixOS or x86_64 Linux, from the repository root, in
`NIXPKGS_ACCEPT_ANDROID_SDK_LICENSE=1 nix-shell --arg withEmulator true`. Everything written goes
under `build/`, which git ignores. The scripts are in `tool/release_gate/`.

1. **Build** and sign with a throwaway key: create one with `keytool` under `build/`, name it in
   `apps/arr_client/android/key.properties` (see [CONTRIBUTING.md](../CONTRIBUTING.md)), build with
   `flutter build apk --release --split-per-abi`, then delete `key.properties`.
2. **Servers**: a stack of its own, so nothing shared is touched.

   ```sh
   export RADARR_PORT=27878 SONARR_PORT=28989 QBITTORRENT_PORT=28080 HTTPS_PORT=28443
   docker compose -p arrgate -f tool/devstack/compose.yaml up -d \
     radarr sonarr qbittorrent https-proxy media-init
   tool/release_gate/seed.py --project arrgate --out build/keys.json \
     --radarr-port $RADARR_PORT --sonarr-port $SONARR_PORT --qbittorrent-port $QBITTORRENT_PORT
   ```

   Container names are as podman-compose makes them (`arrgate_radarr_1`).
3. **Emulator**: a `google_apis` x86_64 image (root `adb`, TalkBack), headless, on a free port.

   ```sh
   adb -s $SERIAL root
   adb -s $SERIAL install apps/arr_client/build/app/outputs/flutter-apk/app-x86_64-release.apk
   tool/release_gate/capture.sh $SERIAL start
   ```

4. **Connection check**, which leaves the app set up for what follows:

   ```sh
   tool/release_gate/connect.py $SERIAL build/keys.json --radarr-port $RADARR_PORT \
     --https-port $HTTPS_PORT --qbittorrent-port $QBITTORRENT_PORT
   ```

   For a changed certificate, remove `/certs/server.crt` and `server.key` in the proxy container and
   restart it; the app must refuse it until it is accepted in the app.
5. **200% text**: `adb -s $SERIAL shell settings put system font_scale 2.0`, then
   `tool/release_gate/walk.py $SERIAL build/walk200`. Read the screenshots. Set the scale back to
   1.0.
6. **TalkBack**: `talkback.py $SERIAL on` (on a new emulator the first one exits with 1 and says
   to run it again; before it,
   `adb shell pm grant com.google.android.marvin.talkback android.permission.POST_NOTIFICATIONS`),
   `talkback.py $SERIAL off`, then `walk.py --talkback $SERIAL build/speech`. Read the
   `*.speech.txt` files. The touchscreen it swipes on is that of the Pixel 6 emulator.
7. **Secrets and traffic**, after the above:

   ```sh
   tool/release_gate/audit.py device $SERIAL build/keys.json build/audit
   tool/release_gate/capture.sh $SERIAL pull build/app.pcap
   tool/release_gate/audit.py traffic build/app.pcap build/keys.json
   ```

   `traffic --since $(adb shell date +%s)` limits it to what follows, for example after turning
   third-party artwork off.

   A script that exits with a status other than 0 has not passed; `audit.py` says `NOT CHECKED`
   where it could not look. `walk.py` does not fail on its findings: read them.
8. **By hand**: add a movie and a series from the search, the series at 200% and with TalkBack too
   (`walk.py` does not); mark a grab failed, remove it from the blocklist
   (`seed.py --push-only` refills the queue); remove a queue entry; read the diagnostic log and share
   it.
9. **Clean up**: `adb -s $SERIAL emu kill`, `docker compose -p arrgate -f tool/devstack/compose.yaml
   down -v`, and delete `build/keys.json` and the throwaway key. podman-compose may leave the
   `media-init` container, volumes and network behind.
