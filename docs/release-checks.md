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

### Widget-level accessibility checks on the Sonarr screens (T159, Sonarr part)

What ran, in widget tests (`packages/ui/lib/testing/accessibility.dart`), and nothing else:

- The checks: no layout error; Flutter's `androidTapTargetGuideline` (48 dp),
  `labeledTapTargetGuideline` and `textContrastGuideline`; and that no icon coloured to mean
  something stands without a label, a tooltip or a text beside it in its own row or tile.
  `expectAccessibleThroughout` runs them at every scroll position of a screen (top, every 250 dp,
  end). `expectAccessible` runs them on what is shown and, as the app follows the platform's
  brightness, in the other theme too (the test flips the platform brightness and back). A control
  that Flutter's tap target guideline reports as small only because it is partly scrolled out of
  sight is not counted: it counts when the widget itself is under 48 dp. Flutter's guideline also
  looks away from a control that touches the edge of the window or of a list, such as an
  edge-to-edge row, so the helper checks the size of the widget of every labelled tappable node
  itself (the biggest widget carrying the label; a hit area bigger than the widget is not told
  apart). A scroll that does not reach the end of the screen within `pages` drags (40 by default)
  fails instead of passing. A run in the other theme fails if the theme did not change (a forced
  theme mode, or no dark theme). Tests of the helper cover a bad control above and below the
  fold, an edge-to-edge row of 20 dp, the page cap, a failure in the dark theme only and a theme
  that does not follow the platform.
- Sonarr module screens, at 200% text on a 320 dp window and at normal text on a 412 dp window, in
  the light and the dark theme, at every scroll position: series, season, specials, episode with
  and without a file, the menu of a series, saved data while offline, a failure with nothing
  saved, an item gone, over the 4.0.20.3014 fixtures. At 200% on 320 dp also: those screens with a
  series and episode title of 90 characters, one long word, Japanese, Arabic and Cyrillic; and,
  over the 5.0.0.3041 fixtures (recorded for #197), the anime
  series and the standard series with a file, their season 1, and three episodes
  (`packages/modules/sonarr/test/widget/accessibility_test.dart`). The 5.0 fixtures were not used
  beyond series, season and episode screens.
- The screens the app shares between services, with fake modules that answer with series, shows
  and episodes (the module's fake cannot be imported into the app's tests): library list, grid,
  selection and filters (also with the long and non-Latin titles above, on movie items), add,
  search, calendar, wanted, queue, history, blocklist, item history, manual import, interactive
  search with its confirmation and filters, the Bazarr subtitles block and the download progress
  block on an item, instances and notification settings. They ran in the existing 200% tests of
  those screens, in both themes, at every scroll position.
- Not run: 5.0 fixtures on any screen but series, season and episode, any text scale other than
  2.0, any width but 320 and 412 dp for the module screens, a series (not movie) library with long
  titles in the app tests.
- Found and fixed with it: the root folder, quality profile and similar dropdowns of the add and
  edit forms read their value only, or nothing while none was chosen, without the name of the
  field; and coloured placeholder icons that were not declared decoration.


These checks do not show how TalkBack reads a screen. **Needs a person with TalkBack**, on a
Sonarr instance: the reading order of every screen above, where the focus goes after a dialog, a
sheet or the menu closes, and what is announced when a task finishes; also the screens above at
200% on a device, which a widget test's fonts do not stand for.

### Where the real servers differ from the fakes and fixtures

- The fixtures are all from 4.0.20.3014 ([#186](https://github.com/arr-client/arr-client/issues/186)).
  4.0.0.748 has no `tmdbId`, `previousAiring` or `minUpgradeFormatScore`; 5.0.0.3041 adds
  `seasonTypes`, `translations`, `language` and more. The app read both.
- The fake Sonarrs (`integration_test/support/fake_manage.dart`, `fake_services.dart`) have standard
  series only, with the seasons 1 and 2, no season 0, no anime or daily type, no absolute
  episode numbers and no series statistics. Real data has all of them; the only one that led to a
  finding is [#185](https://github.com/arr-client/arr-client/issues/185) (absolute numbers of anime
  and the dates of daily series were not shown). The app now shows them; that is tested against the
  recorded responses of 4.0.20.3014, 4.0.0.748 and 5.0.0.3041 (an anime and a daily series are
  among them) and against records changed by hand, and it has not been looked at on a real server's
  screens.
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
  Widget-level guideline checks at 200% ran on them, see above; they are not a run with TalkBack.
- Time zones other than GMT and America/Los_Angeles, and a daily series' date as a person reads it.
- Concurrent edits (two phones), and Sonarr under load or with a database that is being locked.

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
