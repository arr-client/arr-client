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

Three more rounds followed, all on 2026-12-03 (UTC), each recorded below with its own table and its
own "Not run" list:

- [Round 2](#round-2-the-minimum-and-the-beta-with-downloads) ran what the first could not, on
  Sonarr 4.0.0.748 and 5.0.0.3041. It found one wrong display
  ([#196](https://github.com/arr-client/arr-client/issues/196): on 4.0.0.748 an episode with a file
  shows no file) and one cosmetic one ([#198](https://github.com/arr-client/arr-client/issues/198)).
- [Round 3](#round-3-searches-a-real-download-scale-failures-update) ran searches, a real download
  and import, libraries of 500 and 1500 series, failures and an update over the first beta. It found
  [#206](https://github.com/arr-client/arr-client/issues/206) to
  [#209](https://github.com/arr-client/arr-client/issues/209) and confirmed #196.
- [Round 4](#round-4-the-fixes-re-checked-on-the-current-build) re-checked every user-visible fix on
  a release build of main (78f758e) against both versions, and looked at anime and daily series. It
  found two defects ([#218](https://github.com/arr-client/arr-client/issues/218),
  [#219](https://github.com/arr-client/arr-client/issues/219)).

What is still open, and what only the owner can do, is in
[Needs the owner](#sonarr-what-is-left-for-the-owner) at the end of the Sonarr rounds.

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
| 1 | Version below the minimum | 3.0.10 | Pass: "not supported", can be saved anyway, is not offered when adding. It is offered in the Bazarr link chooser ([#184](https://github.com/arr-client/arr-client/issues/184); fixed, see round 4) |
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

### What ran on 5.0.0.3041 in round 1, and nothing else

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

- The fixtures were all from 4.0.20.3014 ([#186](https://github.com/arr-client/arr-client/issues/186)),
  until round 2 added 4.0.0.748 and 5.0.0.3041. 4.0.0.748 has no `tmdbId` or `minUpgradeFormatScore`
  (round 1 said `previousAiring` too, which was wrong: it is there where an aired episode is
  monitored); 5.0.0.3041 adds `seasonTypes`, `translations`, `language` and more. The app read both.
- The fake Sonarrs (`integration_test/support/fake_manage.dart`, `fake_services.dart`) have standard
  series only, with the seasons 1 and 2, no season 0, no anime or daily type, no absolute
  episode numbers and no series statistics. Real data has all of them; the only one that led to a
  finding is [#185](https://github.com/arr-client/arr-client/issues/185) (absolute numbers of anime
  and the dates of daily series were not shown). The app now shows them; that is tested against the
  recorded responses of 4.0.20.3014, 4.0.0.748 and 5.0.0.3041 (an anime and a daily series are
  among them) and against records changed by hand. Round 1 had not looked at it on a real server's
  screens; [round 4](#round-4-the-fixes-re-checked-on-the-current-build) did, on 4.0.0.748 and
  5.0.0.3041.
- The `include` parameters, read on the real servers in round 4. The app asks for `includeEpisode`
  and `includeSeries` on the queue: on 4.0.0.748 and on 5.0.0.3041, `GET queue?includeEpisode=true&includeSeries=true`
  returns each record with its `episode` (with `absoluteEpisodeNumber` and `airDate`) and its
  `series`, and the same request without the parameters returns no `episode`. For an episode, the
  app asks for `includeSeries` and `includeEpisodeFile`: 5.0.0.3041 honours them on the list
  (`GET episode?seriesId=`), 4.0.0.748 **ignores them on the list** (no `series`, no `episodeFile`
  on an episode that has a file, which is [#196](https://github.com/arr-client/arr-client/issues/196)),
  but `GET episode/{id}` returns both on either version, which is what the app falls back to. Until
  round 4 the queue part was not checked: the recordings of 4.0.0.748 and 5.0.0.3041 were made
  before the app asked, and the docs said so.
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

### Not run in round 1

Rounds 2 to 4 ran most of these; what is still not run is listed under "Not run in round 2", "Not run in
round 3" and "Not run in round 4".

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

### Round 2: the minimum and the beta, with downloads

Findings of this round: #196 and #198. Both are fixed on main and were checked again on a release
build in [round 4](#round-4-the-fixes-re-checked-on-the-current-build).

Date: 2026-12-03, about 05:30 to 07:00 UTC. Build: a release build (R8, signed with a throwaway key,
x86_64 only) of the app as at 6f1000b, on an Android 16 emulator (`google_apis`, Pixel 6), driven
through `adb` and the accessibility tree (`tool/release_gate/ui.py`). The servers were throwaway
containers, each version in its own: Sonarr 4.0.0.748 (`4.0.0.748-ls221`), Sonarr 5.0.0.3041
(`develop-5.0.0.3041-ls213`), qBittorrent **4.4.5** from the new `qbittorrent-4` profile of the dev
stack ([#188](https://github.com/arr-client/arr-client/issues/188); both Sonarrs accepted it as
download client), Bazarr 1.5.3 (beside 4.0.0.748) and 1.6.2 (beside 5.0.0.3041), and nginx 1.31.10
as a fake Torznab indexer (five made-up releases) and as the reverse proxy. The series are real
public ones as in round 1; the downloads are 2 MiB files of random bytes with a hand-made torrent
that qBittorrent seeds at once, pushed as releases (on 4.0.0.748 `release/push` wants `downloadUrl`;
`magnetUrl` alone is refused with 400). Both Sonarrs were added to the app, and one of them again
through the proxy and over HTTPS, so that "Sonarr" is 4.0.0.748 and "Sonarr 2" is 5.0.0.3041 below.

Versions: **4.0.0** is Sonarr 4.0.0.748, **5.0** is Sonarr 5.0.0.3041, **qB 4.4** is qBittorrent
4.4.5, **Bazarr 1.5** is 1.5.3, **Bazarr 1.6** is 1.6.2.

| Story | Check | Versions | Result |
|---|---|---|---|
| 4 | Queue: queued, "waiting to import" and "import blocked" with the server's reasons, qBittorrent's figure beside it | 4.0.0 + qB 4.4; 5.0 + qB 4.4 | Pass |
| 4 | Queue entry; manual import of a file (reasons, confirmation, import, "Sonarr reports that the import finished"); the file and the history event on the server | 4.0.0 + qB 4.4; 5.0 + qB 4.4 | Pass |
| 4 | History (grabbed, imported, failed); mark a grab failed; blocklist; remove from the blocklist | 4.0.0; 5.0 | Pass; each read back on the server |
| 4 | Remove from the queue: four selected at once (two more shared a download and went with them), with removal from the client chosen; one with "block", which added it to the blocklist | 4.0.0 (four); 5.0 (one) | Pass |
| 4 | qBittorrent 4.4.5 signs in (user name and password) and its progress shows in the queue | qB 4.4 | Pass |
| 4 | Interactive search of an episode and of a season (five releases, the rejections of each), a rejected release grabbed after the warning (a season pack grabbed as six history rows, as on 4.0.20) | 4.0.0 (episode); 5.0 (season) | Pass |
| 4 | Search automatically for a series, read back as `SeriesSearch` and a grab | 5.0 | Pass |
| 2 | Season screen, episode screen; season and episode monitoring switches, each read back; delete an episode file (the file and the server's record gone); refresh and rescan a series | 5.0 | Pass |
| 2 | Season and episode screens of an episode that has a file | 4.0.0 | **Finding** [#196](https://github.com/arr-client/arr-client/issues/196): the row has no quality and size, the episode screen says "No file" and has no delete button, and its first row says "Series" instead of the title |
| 2 | Delete a series (files kept) | 4.0.0 (through the proxy); 5.0 | Pass on the server; [#198](https://github.com/arr-client/arr-client/issues/198): the screen stays open saying the item no longer exists |
| 2 | Edit a series (quality profile, series type, tag), then every field of the series compared with the one read before | 5.0 | Pass: only `qualityProfileId`, `seriesType` and `tags` differ; `translations` and `seasonTypes` are kept |
| 3 | Add a series with a **second root folder**, a **second quality profile** (HD-1080p), a tag and monitor "pilot"; read back | 4.0.0 | Pass: path under the second folder, profile 4, tag 1, one of 80 episodes monitored |
| 2 | Library filters combined (state Missing, Monitored, a quality profile of one service): the result is the one series that holds all three | 4.0.0 and 5.0 in one library | Pass. A quality profile or tag filter of one service leaves out the series of every other service, as the code says |
| 4 | Calendar (agenda, month, "downloaded today"); wanted (missing and cutoff unmet); Home with health and disk space | 4.0.0 and 5.0 together | Pass |
| 2 | Time zones beyond GMT and America/Los_Angeles: Pacific/Pago_Pago (UTC-11), Asia/Kathmandu (+5:45), Pacific/Chatham (+12:45 in June), Pacific/Kiritimati (+14), set on the device while the app ran: the air date of an episode of 2010, and "today" on Home | 4.0.0 | Pass: 04:00 UTC read 5:00 PM the day before, 9:45 AM, 4:45 PM and 6:00 PM, and Home followed the day |
| 10 | Notifications "Item imported" and "Download failed or needs attention", for an import through the API and a grab marked failed through the API | 4.0.0 and 5.0 | Pass: one notification each, with the release's name |
| 10 | Notification "Health problem": qBittorrent stopped, so that "download client unavailable" came up | 4.0.0 and 5.0 | Pass: titled "Server error", with the server's message |
| 1 | A saved HTTPS service with a self-signed certificate, accepted after comparing the fingerprint with the file | 5.0 | Pass |
| 1 | The same server presents another certificate: refused as "Certificate changed", the old and the new fingerprint shown, the new one trusted, connects | 5.0 | Pass |
| 1 | A certificate signed by a private authority: refused, the authority's file imported (file chooser; its fingerprint compared), connects with no review, saved | 5.0 | Pass |
| 1 | A reverse proxy with its own login page: "Got a web page instead" | 5.0 behind nginx | Pass |
| 1 | A proxy that needs a custom header: "Access refused" (403), then connects once the header is given | 5.0 behind nginx | Pass |
| 1 | A proxy with basic authentication and a custom header: "API key rejected" with the hint about the proxy's own sign-in, then connects with both | 4.0.0 behind nginx | Pass |
| 10 | The subtitles block on a series and an episode, and the Bazarr screen of an episode: missing languages, subtitle files, "Search providers", "Search and download", "Synchronize", "Delete subtitle" | 4.0.0 + Bazarr 1.5; 5.0 + Bazarr 1.6 | See below |

Bazarr, in detail. The subtitle files were made-up files next to ffmpeg-made videos (Bazarr could not
read the random-byte files). **Synchronize** changed the file (the cue timings moved) and **Delete
subtitle** removed it, and the list updated, on Bazarr 1.5 and on 1.6. **Search providers** and
**Search and download** were sent and answered ("The providers offered no subtitles", "Request sent to
Bazarr"), but the containers could not reach any provider (Bazarr logged a connection error to
podnapisi.net and throttled it), so **no subtitle was found or downloaded**. A first try on Bazarr
1.5 failed with 500 on synchronize and delete: a hand-made language profile without
`audio_only_include` made Bazarr raise a `KeyError`. The app reported "The server reported error 500"
correctly, and after the profile was corrected both worked.

The background check was started by hand once with `cmd jobscheduler run -f` (the baseline run); the
later ones came by themselves, 15 minutes apart, as WorkManager schedules them, and the events were
made between the first and the second.

#### Not run in round 2

- A subtitle that Bazarr finds and downloads from a real provider (no provider was reachable), and
  the search results screen with results.
- A download that actually downloads or imports a real video; a Sonarr under load or with a locked
  database; two phones editing at once; a library of hundreds of series.
- 5.0: search automatically for one episode and one season.
- 4.0.0: interactive search of a season, search automatically for a season or an episode.
- A physical device, Android versions other than 16, the arm64 APK, and 200% text or TalkBack on the
  season, episode, add and subtitles screens.
- Time zones with a daylight-saving change on an airing day, and other languages.
- Notifications over days, and "Health problem" for a warning that becomes an error.

### Round 3: searches, a real download, scale, failures, update

Verdict: **no data loss, no crash, no write of a field the user did not change**. One real defect
that was already open ([#196](https://github.com/arr-client/arr-client/issues/196), confirmed again
after a real import) and four smaller findings: [#206](https://github.com/arr-client/arr-client/issues/206)
(a series with finished queue entries that cannot be imported reads "Downloading"),
[#207](https://github.com/arr-client/arr-client/issues/207) (history event "download ignored" reads
"Other event"), [#208](https://github.com/arr-client/arr-client/issues/208) (wording of a rejected
API key) and [#209](https://github.com/arr-client/arr-client/issues/209) (name of the Filters button
with a filter on). All five were fixed on main afterwards (#196 in
[PR #200](https://github.com/arr-client/arr-client/pull/200)) and were looked at again in
[round 4](#round-4-the-fixes-re-checked-on-the-current-build). Sonarr stays **partly** verified: see
"Not run in round 3" and round 4.

#### What was run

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

#### Results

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
| 2 | Delete an episode file | 4.0.0 | **Cannot be reached**: after a real import the episode says "Downloaded" but "File: No file" and offers no delete, which is [#196](https://github.com/arr-client/arr-client/issues/196) (fixed in [PR #200](https://github.com/arr-client/arr-client/pull/200); round 4 passed it on 4.0.0.748) |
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

#### Not run in round 3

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

### Round 4: the fixes re-checked on the current build

Verdict: **no data loss, no crash, no wrong write**. Every user-visible fix of rounds 1 to 3 was looked
at again on a release build of main, on both Sonarr 4.0.0.748 and Sonarr 5.0.0.3041. All held except
one: the snackbar of [#187](https://github.com/arr-client/arr-client/issues/187) still stays after Back
in the repro of that issue ([#218](https://github.com/arr-client/arr-client/issues/218)). One wrong word
was found in the interactive search line of an anime release
([#219](https://github.com/arr-client/arr-client/issues/219)). An anime and a daily series, which the
earlier rounds could not add, were added from Sonarr's own metadata source and checked on real
screens for the first time. Sonarr stays **partly** verified: see "Not run in round 4" and "What is
left for the owner".

#### What was run

On 2026-12-03 (UTC), a release build (R8, throwaway PKCS12 key made outside the repository and
deleted, x86_64 only: `flutter build apk --release --target-platform android-x64 --split-per-abi`)
of **78f758e**, which is main with the fixes of #183 to #188, #194, #196, #198 and #206 to #209
and the features for absolute numbers, daily dates and the "Needs attention" state. It ran on an
Android 16 (API 36) emulator (`google_apis`, Pixel 6, software graphics, no window), driven through
`adb` and the accessibility tree (`tool/release_gate/ui.py`) with `uiautomator dump` for the
accessibility names. The servers were throwaway podman containers, each Sonarr with a qBittorrent of
its own:

- Sonarr **4.0.0.748** (`lscr.io/linuxserver/sonarr:4.0.0.748-ls221`) and Sonarr **5.0.0.3041**
  (`develop-5.0.0.3041-ls213`), each with qBittorrent **4.4.5** (`4.4.5-r3-ls230`, the image of the
  dev stack's `qbittorrent-4` profile, started by hand so that its web port is the same inside and
  outside the container, which 4.4's host header check needs; save path set to the shared folder).
- Sonarr 3.0.10.1567 (`3.0.10.1567-ls218`) and Bazarr 1.6.2 (`v1.6.2-ls374`), only for #184, and
  removed after it.
- nginx 1.31.10 as an HTTPS reverse proxy with a throwaway self-signed certificate (made for the
  run) in front of Sonarr 4.0.0.748 under a sub-path.
- A fake Torznab indexer (a 100 line Python server, not kept) that offers eleven made-up releases as
  real `.torrent` files with a web seed on the same server, so qBittorrent really downloads them with
  no peers or tracker. The files are ffmpeg test videos (`testsrc` and `sine`): an 11 minute one
  (4.6 MiB), which Sonarr imports by itself, and a 30 second one, which Sonarr rejects as a "Sample", so
  that Sonarr holds a finished download it will not import. Sonarr's minimum quality sizes were set to
  0. Everything was dummy data.
- The metadata source of Sonarr was reachable, so the series are real public ones: **Pioneer One**
  (standard), **Cowboy Bebop** (anime) and **The Daily Show** (daily). In Cowboy Bebop season 1
  episode 13 is absolute 1 and episode 1 is absolute 2, so the two numberings really differ. Firefly
  and Last Week Tonight were added and deleted for the add and delete checks.

One interruption: another session's debug build was installed on the same emulator in the middle of
the run (the adb server and the emulator were shared), which uninstalled the release build and took
the app's saved services and Notifications switches with it. It was noticed from a changed app uid,
a 138 MB base APK and a Dart VM service line in the log. The emulator was started again with a clean
image, the same release build installed, the services added again and the notification check redone;
everything below was seen on the release build of 78f758e.

#### Results

Versions: **4.0.0** is Sonarr 4.0.0.748, **5.0** is Sonarr 5.0.0.3041, **3.0.10** is Sonarr 3.0.10.1567.
"Both" means both 4.0.0 and 5.0 in one library with both added to the app.

| Fix or check | Versions | Result |
|---|---|---|
| [#196](https://github.com/arr-client/arr-client/issues/196) after a real import: the season row of an episode with a file shows its quality and size ("WEBDL-480p · 4.6 MiB"); the episode screen shows the series name as its first row, and a File block with quality, size, language, video, audio and path; "Delete file" names the path, and afterwards the server has no `episodefile`, the history says "File deleted" and the screen says "No file" | 4.0.0 | Pass |
| #196: delete an episode file | 5.0 | Pass: file and record gone on the server |
| [#198](https://github.com/arr-client/arr-client/issues/198) delete a series from its own screen (files kept) | Both | Pass: the screen is left at once (4.0.0: back to the page the series was opened from; 5.0: to the Library), the series is gone from the server, no "no longer exists" page |
| [#206](https://github.com/arr-client/arr-client/issues/206) a series whose only queue entry is a finished download Sonarr will not import reads "Needs attention" in the library, and the same on its episode rows (season screen, wanted list); 4.0.0 sends it as `importPending` with the warning "Sample", 5.0 as `importBlocked` with "Sample" | Both | Pass |
| #206: a series with a download that is being transferred (qBittorrent limited to 2 KiB/s; the row read "Downloading" and the qBittorrent line "2% · Downloading", 4.5 KiB/s) reads "Downloading"; one with both kinds of entries reads "Downloading" (the order the code documents); after the entries were removed and the library refreshed, "Partly downloaded" | Both | Pass |
| #206: an entry that is only `importPending` with no warning does not change the state | - | **Not run**: the state lasts seconds, it was not caught; see below |
| [#207](https://github.com/arr-client/arr-client/issues/207) a blocked entry removed from the queue with "Remove from the download client" off: Sonarr writes `downloadIgnored`; the Activity history says "Download ignored" with "Message: Manually ignored", and so does the series history ("Download ignored · Season 1, episode 1 · absolute 2") | Both | Pass (with the client box on, Sonarr writes no event) |
| [#208](https://github.com/arr-client/arr-client/issues/208) a wrong API key typed into the service: Services says "API key rejected" and "The app has stopped trying it. Edit the service to correct the API key, or retry."; Home, Library and the series screen (saved data) say "The API key was rejected. Edit the service to correct the API key." with Retry; the test says "The server refused the API key. Copy it again from the server's settings. If a proxy in front asks for its own sign-in, fill in basic authentication under Advanced."; the right key connects again (5.0; on 4.0.0 the same wording on Services, Home, Library and the series screen) | Both | Pass |
| [#209](https://github.com/arr-client/arr-client/issues/209) the Filters button of the library, from `uiautomator dump`: `content-desc="Filters, 1 on"` with one filter, "Filters" with none | Both (one library) | Pass |
| [#184](https://github.com/arr-client/arr-client/issues/184) Bazarr 1.6.2, "Linked services": the Series choice lists None, the 4.0.0 and the 5.0 service, and not the 3.0.10 service that was saved anyway as unsupported | 3.0.10 hidden; 4.0.0, 5.0 listed | Pass |
| [#187](https://github.com/arr-client/arr-client/issues/187) open a series, delete it on the server, toggle Monitored (snackbar "This item no longer exists on the server." with Close), press Back | Both | **Fail**: the snackbar is still on the Library after Back and stays until Close; it goes when another tab is chosen. [#218](https://github.com/arr-client/arr-client/issues/218) |
| [#185](https://github.com/arr-client/arr-client/issues/185), anime (Cowboy Bebop): episode list ("Season 1, episode 1 · absolute 2", "Season 1, episode 13 · absolute 1"); history of the series ("Imported · Season 1, episode 13 · absolute 1"); wanted ("S01E26 · absolute 26 · Session #26: ..."); calendar, Downloaded ("Cowboy Bebop - S01E05 (#9) - ..."); queue rows ("S01E01 · absolute 2" above the state); manual import ("S01E01 · absolute 2 · Session #2: Stray Dog Strut"); episode screen ("Season 1, episode 5 · absolute 9") | Manual import 4.0.0; episode list and queue rows both; episode screen 5.0; the others both | Pass |
| #185, daily (The Daily Show): Home "Coming up" ("The Daily Show - 2026-12-02 - ..."); wanted ("Wednesday, December 2, 2026 · S31E137 · ..."); calendar, Downloaded ("The Daily Show - 2024-03-05 - Yuval Noah Harari"); queue rows ("Wednesday, March 6, 2024 · S29E15"); manual import ("Wednesday, March 6, 2024 · S29E15 · Chelsea Peretti", then imported); season list ("Monday, February 12, 2024 · Season 29, episode 1") and episode screen | Home and wanted 4.0.0; calendar and queue both; manual import, season list and episode screen 5.0 | Pass |
| #185, interactive search of an anime episode: the line of a release that parsed to an absolute number only | Both | **Finding**: "Numbered season 0, absolute 2". The servers send `seasonNumber` 0 for "no season parsed" ([#219](https://github.com/arr-client/arr-client/issues/219)) |
| The queue's `episode` and `series` (`includeEpisode`, `includeSeries`) are really embedded by the servers; the numbering and dates of queue rows come from them | Both | Pass, read from the API: see "Where the real servers differ" |
| Library: text filter, sort by size on both versions together, the "Needs attention" state filter, filter count in the button's name | Both | Pass |
| Search, open, add (Firefly, monitor all, series type standard), "Already added" after; then delete from the series screen | Both | Pass |
| Monitoring: series switch, read back; season switch and episode switch, each read back and put back | Series both; season and episode 5.0 | Pass |
| Queue: queue entry, remove from queue with and without removal from the client, with a confirmation that says which service; history "Mark as failed" and the blocklist, then "Remove from the blocklist" | Remove both; mark failed and blocklist 4.0.0 | Pass; each read back on the server |
| Manual import of a file Sonarr would not import by itself (sample), through the app, with the confirmation | 5.0 (daily file), 4.0.0 (anime file, opened; and a daily file imported for the notification check) | Pass: "accepted the import", the history has the imported event |
| HTTPS behind the proxy under a sub-path: "Certificate not trusted", the fingerprint on the review screen compared with the one `openssl x509 -fingerprint -sha256` gave on the proxy (equal), trusted, "Connected to Sonarr 4.0.0.748", saved, removed again | 4.0.0 | Pass; the changed certificate and a private authority were not repeated (round 2) |
| Real downloads and imports: Pioneer One episodes 2, 4, 5 and 6 (and 1 on 5.0), Cowboy Bebop episodes 13 (absolute 1) and 5, and the Daily Show episode of 2024-03-05 went from the fake indexer through qBittorrent 4.4.5 into the library by themselves on each server | Both | Pass; the 30 second files stayed as "Import blocked" or "Waiting to import" with the reason "Sample" |
| Notifications "Item imported" and "Download failed or needs attention", switched on for the service after the permission was granted: the first check ran when the switches were turned on (baseline), the next one 15 minutes later by itself (WorkManager; a forced run in between did nothing, "executed before schedule"). Events made between the two: a manual import through the app, and a grab marked failed through Sonarr's API | 4.0.0 | Pass: "Imported" with the release's name, and "Download needs attention" with the release's name, one each; events made before the baseline were not announced |

Observations that are not defects: the Activity tab's History shows the release's name only (no episode number or date), as documented (the numbering is in the history of a series); on 4.0.0.748 a download that qBittorrent has not started shows "Download client warning" with "The download is stalled with no connections"; the library keeps its saved state until a refresh (a series read "Needs attention" after its entry was removed, until Refresh).

#### Not run in round 4

- **Plain `importPending` stays quiet** (#206): Sonarr passes through that state for seconds. The
  poll of the queue every half second did not catch it; switching off completed download handling to
  keep it made 4.0.0.748 drop the entries from the queue instead. The rule is covered by unit tests
  (`queue_effect`) only, not by a real server.
- Season and episode monitoring on 4.0.0.748; the Bazarr chooser with Bazarr 1.5 (the minimum of
  its row).
- The daily series on 4.0.0.748 (season list, episode screen, series history) and its series history
  on 5.0.0.3041; the anime episode screen on 4.0.0.748.
- Notifications for "Health problem"; notifications on 5.0.0.3041 (its switches were not turned on).
- Everything in "Not run in round 3" and "Not run in round 2" that round 4 does not name, among it
  time zones other than GMT and the earlier two, 200% text and TalkBack on a device, concurrent edits
  from two phones, and real subtitle providers.
- The Subtitles block and the actions on it were not looked at: Bazarr was not linked to a Sonarr.

### Sonarr: what is left for the owner

Sonarr 4.0.0.748 and Sonarr 5.0.0.3041 stay **partly verified**. Everything that an emulator, real
servers and the accessibility tree can show has been run at least once on both versions, except the
items under "Not run in round 4" and the older "Not run" lists, and two defects are open. The row
becomes **verified** when the in-scope items below are closed and the owner accepts the person-only
items as outside what this record claims.

In scope, not yet done (a later run can do them without a person):

1. [#218](https://github.com/arr-client/arr-client/issues/218): fix, then repeat the #187 repro on
   both versions.
2. [#219](https://github.com/arr-client/arr-client/issues/219): fix, then read the release line of an
   anime episode again.
3. The rule that a plain `importPending` entry (no warning) leaves the state alone, on a real server.
4. The checks that ran on one version only (see the tables), among them the season and episode
   monitoring switches on 4.0.0.748 and the series history of the daily series.

Needs the owner (a person, a device or a secret that this run did not have), and not claimed by
anything in this record:

- **A physical phone**, and with it **TalkBack**: the reading order of the Sonarr screens, where the
  focus goes after a dialog or the menu closes, what is announced when a task finishes, and 200% text
  on a device. The widget-level checks and `uiautomator` names are not a run with TalkBack.
- **Real subtitle providers**, and **Bazarr search and download** through the app: no provider was
  reachable from the containers, so no subtitle was ever found or downloaded. Synchronize and delete
  ran in round 2 on Bazarr 1.5.3 and 1.6.2, and the Subtitles block of a series was seen on
  4.0.20.3014; none of it was repeated in round 4.
- **The release-key update path**: installing the APK that the release workflow signs over a
  previous release of the same key. Rounds 3 and 4 used a throwaway key, and round 3 re-signed
  beta.1 with it, so the signature check itself was not tried.
- The arm64 and armeabi-v7a APKs, Android versions other than 16 (and 17 in the first gate), and a
  Sonarr behind a publicly trusted certificate or a real reverse proxy of the owner's.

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
