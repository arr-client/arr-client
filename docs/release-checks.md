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
[#188](https://github.com/arr-client/arr-client/issues/188)). Sonarr was **partly** verified after
round 1; it is **verified** since round 7, see
[the matrix](verification-matrix.md) and "Sonarr: what is left for the owner" below.

Six more rounds followed, on 2026-12-03 and 04 (UTC), each recorded below with its own table and its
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
- [Round 5](#round-5-the-last-fixes-and-the-surface-once-more-on-the-final-build) checked #218, #219
  and the numbering of the Activity history on a release build of main (a29d99b) on both versions,
  ran what round 4 had not (notifications on 5.0.0.3041, season and episode monitoring on 4.0.0.748,
  the daily series' history on both, Bazarr linked to Sonarr, a plain `importPending` entry) and went
  once over the Sonarr screens. It found two low findings
  ([#225](https://github.com/arr-client/arr-client/issues/225),
  [#226](https://github.com/arr-client/arr-client/issues/226)).
- [Round 6](#round-6-the-actions-round-5-did-not-repeat-on-the-final-build) ran what round 5 had not
  repeated, on a release build of main (767621b) and both versions: refresh, rescan, the three
  automatic searches, edit, the delete combinations, queue removal, interactive search and grab,
  mark failed, the blocklist, manual import, notifications, slow, cut, restarted and re-keyed servers,
  the proxy cases, Bazarr, 200% text, the dark theme and #225 and #226. No new defect.
- [Round 7](#round-7-what-round-6-did-not-run-and-a-decision-on-what-an-emulator-cannot-show) ran
  what round 6 had not (bulk edit, removing a queue entry with the client kept, a health warning that
  becomes an error, libraries of 500 and 1500 series, the update over v0.1.0-beta.1, the trust step
  after a changed certificate, the sign-in page with a real Sonarr, a plain `importPending` entry
  held live) and decided what an emulator cannot show (a locked database, an answer cut after the
  server did the work, two phones editing). No new defect. Sonarr is **verified**.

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
  brightness, in the light, dark and true black themes (the test flips the platform brightness, then
  swaps the app's theme data for true black, and puts both back). A control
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

Rounds 2 to 5 ran most of these; what is still not run is listed under "Not run in round 2", "Not run in
round 3", "Not run in round 4" and "Not run in round 5".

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
[round 4](#round-4-the-fixes-re-checked-on-the-current-build). Sonarr was **partly** verified at that time (since round 7 it is verified): see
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
screens for the first time. Both defects were fixed afterwards and passed in
[round 5](#round-5-the-last-fixes-and-the-surface-once-more-on-the-final-build). Sonarr was **partly** verified at that time (since round 7 it is verified): see "Not run in round 4" and "What is left for the owner".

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

### Round 5: the last fixes, and the surface once more on the final build

Verdict: **no data loss, no crash, no wrong write**. Both defects of round 4 are fixed and passed on
both versions: the snackbar of [#187](https://github.com/arr-client/arr-client/issues/187) no longer
stays after Back ([#218](https://github.com/arr-client/arr-client/issues/218), also for a file that
was deleted on the server a moment before the app tried to delete it), and the interactive search
line of an anime release reads "Absolute episode 2" instead of "season 0"
([#219](https://github.com/arr-client/arr-client/issues/219)). The Activity history now shows the
numbering of an episode ([#221](https://github.com/arr-client/arr-client/issues/221), fixed by [PR #223](https://github.com/arr-client/arr-client/pull/223)): absolute numbers
of an anime, the day of a daily episode, one row per episode of a pack. Two new findings, both low:
[#225](https://github.com/arr-client/arr-client/issues/225) (a stale "Already added" on a page that
stays on the stack) and [#226](https://github.com/arr-client/arr-client/issues/226) (Bazarr's own
reason for a failed provider search is not shown). Sonarr was **partly** verified at that time (since round 7 it is verified): see "Not run in
round 5" below for what is missing, and "What is left for the owner".

#### What was run

On 2026-12-04 (UTC, from about 07:30 to 08:45), a release build (R8, throwaway PKCS12 key made
outside the repository and deleted, x86_64 only: `flutter build apk --release --target-platform
android-x64 --split-per-abi`) of **a29d99b**, which is main with the fixes of issues #218 (PR #224, a message of a
pushed page goes when the page is left), #219 (PR #222) and #221 (PR #223). It ran on an Android 16 emulator
(`google_apis`, Pixel 6, software graphics, no window) with an adb server and an emulator port of its
own, so that no other session's adb could reach the device; every adb call named the device. It was
driven through `adb` and the accessibility tree (`tool/release_gate/ui.py`). The servers were
throwaway podman containers, each Sonarr with a qBittorrent of its own:

- Sonarr **4.0.0.748** (`4.0.0.748-ls221`) and Sonarr **5.0.0.3041** (`develop-5.0.0.3041-ls213`),
  each with qBittorrent **4.4.5** (`4.4.5-r3-ls230`, started by hand with the same web port inside and
  outside, save path set to the shared folder). Bazarr **1.6.2** (`v1.6.2-ls374`), linked to Sonarr
  5.0.0.3041 and synchronised with it (three series, a language profile "EN" for them). nginx 1.31.10
  as an HTTPS reverse proxy with a throwaway self-signed certificate and basic authentication, in
  front of Sonarr 4.0.0.748 at the root path.
- A fake Torznab indexer (a 100 line Python server, not kept) with made-up releases as real `.torrent`
  files with a web seed on the same server, and ffmpeg test videos (`testsrc`, `sine`): an 11 minute
  one (4.6 MiB) that Sonarr imports by itself and a 30 second one that it rejects as a "Sample".
  The releases include the anime names of [PR #222](https://github.com/arr-client/arr-client/pull/222)
  (`[Group] Cowboy Bebop - 02 [720p]`, `- 01-03`, `(01-26) Batch`), a release named with season and
  episode, and daily releases named by their date. Sonarr's minimum quality sizes were set to 0.
- The series are real public ones, as in round 4: Pioneer One (standard), Cowboy Bebop (anime), The
  Daily Show (daily); Firefly for the add and delete checks. Downloads of the two Sonarrs came through
  RSS sync (started by hand) and through the app's own interactive search.
- A pass-through proxy (50 lines of Python, not kept) for the one check that needed a state the server
  holds for seconds: see "A plain `importPending` entry" below.

Versions: **4.0.0** is Sonarr 4.0.0.748, **5.0** is Sonarr 5.0.0.3041. "Both" means both, each
added to the app as a service of its own. Where a check ran on one version only, the column says so.

#### Results

| Check | Versions | Result |
|---|---|---|
| [#218](https://github.com/arr-client/arr-client/issues/218): open a series, delete it on the server (`DELETE series/4`), toggle Monitored (message "This item no longer exists on the server." with Close), press Back | Both | Pass: the Library shows no message, and the series is gone from the list |
| #218, the late 404 of a file: open the episode screen of an episode with a file, delete the file on the server (`DELETE episodefile`), then "Delete file" and confirm in the app | 4.0.0 (anime episode S01E05), 5.0 (Pioneer One episode 4) | Pass: the screen says "No file" with "This item no longer exists on the server." while it is open; after Back, the season screen shows no message |
| [#219](https://github.com/arr-client/arr-client/issues/219): interactive search of Cowboy Bebop season 1 episode 1 (eight releases) | Both | Pass: "[Group] Cowboy Bebop - 02 [720p]" reads "Absolute episode 2"; "- 01-03" reads "Absolute episodes 1-3"; "(01-26) Batch" reads "Absolute episodes 1-26". The releases that Sonarr parsed to a season and an episode (`Cowboy.Bebop.S01E05...`, `Pioneer.One.S01E02...`) and a daily one have no numbering line, as the code says (the line is only there where a release has absolute numbers). Read from the server: the three anime releases arrive with `seasonNumber` 0, `episodeNumbers` empty and `absoluteEpisodeNumbers` set. A release with season, episodes and absolute numbers together ("Numbered season 1, episodes 5, 6, absolute 105, 106") was not on offer: it is covered by the tests of PR #222 only |
| #219, a whole-season interactive search of the anime (season 1, 26 episodes) | 4.0.0 | Not usable on this indexer, and not an app fault: Sonarr searches the 26 episodes one after the other and took longer than the app's 2 minutes, so the app said "The server did not answer" (its own text says the search "can take up to 2 minutes") |
| [#221](https://github.com/arr-client/arr-client/issues/221) (PR #223): Activity, History | Both | Pass: a three-episode pack gives three rows "Imported ~ S01E02 · absolute 3", "S01E01 · absolute 2", "S01E13 · absolute 1" (and three "Grabbed"); a daily episode "Imported ~ Tuesday, March 5, 2024 · S29E14"; the service is named on each row; "Mark as failed" has the numbering in its name |
| A plain `importPending` entry (no warning) leaves the state alone (#206) | 4.0.0, 5.0 | Pass, with the server's payload replayed: see below |
| Season and episode monitoring switches, each read back on the server (Pioneer One) | 4.0.0 | Pass: the season switch off read `monitored: false` for the season, and Sonarr set its six episodes to false with it; on again, the season read `true` and the six episodes read `true`. The episode switch of episode 4 off read `false` for that episode only, on again read `true` for all six |
| The anime episode screen (Cowboy Bebop S01E05) of an episode with a file: "Season 1, episode 5 · absolute 9", state "Downloaded", File block with quality and size, "Delete file" | 4.0.0 | Pass |
| The daily series (The Daily Show): season list ("Monday, February 12, 2024 · Season 29, episode 1"), episode screen ("Tuesday, March 5, 2024 · Season 29, episode 14", with its File block) | 4.0.0 | Pass |
| The daily series' history on the series screen ("Imported · Wednesday, March 13, 2024 · Season 29, episode 19", "Grabbed · ...") | 4.0.0, 5.0 | Pass; on 5.0 also "Download failed · Monday, March 25, 2024 · Season 29, episode 21" after a grab was marked failed |
| The series history of the anime (Cowboy Bebop): "Imported · Season 1, episode 2 · absolute 3" and the others of the pack | 5.0 | Pass |
| Notifications, three switches of the service turned on after the permission was granted (through `pm grant`: the system's question was not exercised): a check ran when they were turned on (baseline). Events made after it: 18 by the next check (imports of several releases, a grab marked failed, a health error; their make-up was not itemised); then, after that check, four imports and one failed grab | 5.0 | Pass: the check after the first batch posted one notification "18 new events - Open the app to see them" (more than five events of one service in one check become a summary, as the screen says); the next one posted five: "Imported" for each of the four releases, and "Download needs attention" for the failed grab, each with the release's name and the service as sub text. With qBittorrent stopped, "Health problem" gave two notifications titled "Server error", with the server's own messages ("Unable to communicate with qB. Failed to connect to qBittorrent, please check your settings." and "All download clients are unavailable due to failures"). The checks came by themselves, with no forced run; their exact minutes were not recorded |
| Bazarr 1.6.2 linked to Sonarr (the "Linked services" choice names the service; Bazarr itself is linked to it): the Subtitles block | 5.0 | See below: the block and the Bazarr screen show; the search finds nothing because no provider is reachable |
| Library: text filter ("bebop", with the clear button), sort by size on disk (ascending and descending), a state filter (the button reads "Filters, 1 on" and "Filters" with none, #209), the states Missing, Partly downloaded, Unmonitored and Downloading, and a refresh that clears a stale "Downloading" | Both (as services in one library) | Pass |
| Series, season and episode screens, with their blocks (File, History, In the queue), for standard, anime and daily series | Both | Pass |
| Search and add (Firefly, monitor all, series type standard: "Already added" afterwards), then delete from the series screen | 4.0.0 | Pass on the server (the series was gone); one stale page: [#225](https://github.com/arr-client/arr-client/issues/225) |
| Home: coming up (the daily series by its date), downloaded today ("Cowboy Bebop - S01E06 (#10) - ..." with the absolute number, "The Daily Show - 2024-03-28 - ..."), health ("Error · ..." for the stopped qBittorrent, "Warning · New update is available"), disk space | Both | Pass |
| Calendar (agenda, month and downloaded tabs, a chooser of the services shown), Wanted (missing, with its search buttons shown) | Both | Seen on screen only; no search was started |
| Queue and queue entry: "Waiting to import" with its warning ("Sample") and its reason, qBittorrent's "100% · Downloaded"; "Download client unavailable · Grabbed in 13 min" for releases the server holds while its download client is stopped | Both | Pass |
| Manual import of the 30 second file Sonarr rejected as a "Sample" (Cowboy Bebop S01E06): the reasons, the confirmation that says what is deleted, the import; "Sonarr reports that the import finished", and the file, history event and "Downloaded today" on Home | 4.0.0 | Pass |
| Interactive search of an episode and grab of one release (Cowboy Bebop S01E04): grabbed, downloaded by qBittorrent, imported by Sonarr | 4.0.0 | Pass; read from the history |
| Activity, History: "Mark as failed" on a grab, with its confirmation | 4.0.0 (through the app), 5.0 (through the API, for the notifications) | Pass; read back: a "downloadFailed" event and an entry in the blocklist |
| Blocklist: the list, and "Remove from the blocklist" for one entry (confirmation names the service) | 5.0 | Pass; the server's blocklist went from two entries to one |
| HTTPS with a self-signed certificate behind a proxy with basic authentication, at the root path: "Certificate not trusted", the SHA-256 fingerprint on the review screen compared with the one `openssl x509 -fingerprint -sha256` gave on the proxy (equal), trusted; then "API key rejected" with the hint about the proxy's own sign-in (the proxy answered 401); then basic authentication filled in under Advanced: "Connected to Sonarr 4.0.0.748"; saved, and its library read | 4.0.0 | Pass |

**Bazarr, in detail** (Bazarr 1.6.2 with Sonarr 5.0.0.3041, the episode "The Man From Mars" of Pioneer
One, which has a file). The series screen shows "Subtitles - Bazarr - 1 subtitle missing" with "Manage in
Bazarr"; the episode screen shows "Missing: en" and "No subtitle files. Tracks inside the video are not
listed." with the same button; that button opens the Subtitles screen, which lists "Missing languages:
en" with "Search and download en", "Search providers", and "Subtitle files: No subtitle files". "Search
and download en" answered "Request sent to Bazarr. It may still be working, and a failure may show only
in its log. Refresh to see what changed." "Search providers" answered "The server reported error 500.
Try again later or check the server's log.": Bazarr answered with status 500 and the text "All providers
are throttled" ([#226](https://github.com/arr-client/arr-client/issues/226)). No provider was reachable
from the containers, so no subtitle was found, downloaded, synchronised or deleted; round 2 did
synchronise and delete.

**A plain `importPending` entry** (the rule of #206: an entry that waits to be imported with no
warning says nothing about the series). Sonarr holds a completed download in that state for one to five
seconds, which the app cannot be driven into reading. On both servers it was seen for real: a poll of
`GET queue` every 50 ms during an RSS sync caught entries with `status: completed`,
`trackedDownloadState: importPending`, `trackedDownloadStatus: ok` and no `statusMessages` (three
entries each on 4.0.0.748 and 5.0.0.3041). That payload, with `includeEpisode` and `includeSeries`
as the app asks, was saved, and the app was added a second time through the pass-through proxy, which
answered `GET queue` with the saved payload and passed everything else to the real server. What the
app showed with it: on 5.0.0.3041, Pioneer One (unmonitored, no files) read "Unmonitored" in the
library before and after, its six episode rows on the season screen read "Unmonitored", and the series
screen and Activity listed the three entries as "Waiting to import - 100% - qBittorrent: 100% ·
Downloaded"; on 4.0.0.748 The Daily Show read "Partly downloaded" before and after, and Activity listed
the three entries as "Waiting to import". So the mapping of the real payload is checked on both
versions, and the state while the server really holds the entry is checked by replay only.

Observations that are not defects: a release that Sonarr has already grabbed and imported once is not
fetched again by an RSS sync on 4.0.0.748 (Sonarr's own rule), so repeated grabs of one release from
the fake indexer needed new release names; with the download client stopped, Sonarr 5.0.0.3041 holds
the grab and the app says "Download client unavailable · Grabbed in 13 min" (the server's estimate of
its next try); the library keeps its saved state until a refresh.

#### Not run in round 5

- **Not repeated on the final build**: refresh and rescan, "Search automatically" (series, season,
  episode), editing one or two series, deleting a series with each combination of files and exclusion,
  deleting an episode file with the file still there (only the late 404 and its effect were run),
  removing a queue entry (with and without the client, with "block"), the manual import of a file
  Sonarr would take by itself, the interactive search grab of a rejected release, time zones,
  a changed certificate and one from a private authority, a proxy with a login page or a custom header,
  failures (stopped, stalled, cut, restarted, a changed API key), 500 and 1500 series, and the update
  over an older build. They ran in rounds 1 to 4 on earlier builds; nothing changed in the code that
  they use since round 4 except the fixes of PRs #222, #223 and #224 (issues #219, #221 and #218), but they are not evidence for this build.
- **On one version only** (the other not run in round 5): manual import and the interactive search grab
  (4.0.0 only), the notifications and the Bazarr screens (5.0 only), search and add, the blocklist
  removal and the HTTPS check (one version each, see the table).
- A plain `importPending` entry held by the real server while the app reads it (only by replay).
- A subtitle found and downloaded by Bazarr (no provider was reachable), and Bazarr 1.5.
- A health notification that is a warning that becomes an error, and a notification after days.
- Everything in "Not run in round 4" and the earlier lists that this round does not name, among it:
  concurrent edits from two phones, an action whose answer is cut after the server did the work (the
  "outcome unknown" path), a database that is locked on the server, time zones with a daylight-saving
  change, other languages, other Android versions and the arm64 APK.
- The list "Needs the owner" below.

### Round 6: the actions round 5 did not repeat, on the final build

Verdict: **no data loss, no crash, no wrong write, and no new defect**. Every action of the Sonarr
module that round 5 listed as not repeated on the final build was run against both versions, except
those under "Not run in round 6" (libraries of 500 and 1500 series and the update over an older
build were not run at all; the text of "Search providers" (#226) and the trust step after a changed
certificate were read on 4.0.0.748 only), and
[#225](https://github.com/arr-client/arr-client/issues/225) and
[#226](https://github.com/arr-client/arr-client/issues/226) (fixed by
[PR #227](https://github.com/arr-client/arr-client/pull/227) and
[PR #228](https://github.com/arr-client/arr-client/pull/228)) passed. Sonarr was **partly** verified at that time (since round 7 it is verified): the items under "Not run in round 6" are not covered on this build, and the owner's list is
unchanged.

#### What was run

On 2026-12-04 (UTC, about 12:50 to 15:10), a release build (R8, throwaway PKCS12 key made outside the
repository and deleted, x86_64 only: `flutter build apk --release --target-platform android-x64
--split-per-abi`) of **767621b**, which is main with all known Sonarr fixes (PRs #222 to #224, #227
and #228). It ran on an Android 16 emulator (`google_apis`, Pixel 6, software graphics, no window)
with an adb server and an emulator port of its own and `-s` on every adb call, driven through `adb`
and the accessibility tree (`tool/release_gate/ui.py`). The servers were throwaway podman containers,
a stack of its own: Sonarr **4.0.0.748** and Sonarr **5.0.0.3041**, each with qBittorrent **4.4.5**
(web port the same inside and outside, save path the shared folder), a Bazarr **1.6.2** for each
Sonarr (each linked to its Sonarr and, in the app, to it), and nginx 1.31.10 with seven listeners:
HTTPS with a self-signed certificate and basic authentication (twice, one in front of each Sonarr),
HTTPS with a certificate signed by a throwaway authority (in front of each), a page that answers
every request with an HTML sign-in page, and HTTP that refuses requests without a header (in front of
each). A small TCP pass-through (written for the run, not kept) delayed or cut the answers of each
Sonarr. The fake Torznab indexer was written again for this round (a 100 line Python server, not
kept: made-up release names as real `.torrent` files with a web seed, 11 minute ffmpeg test videos,
one 30 second video that Sonarr rejects as a "Sample"; RSS sync off, so every grab came from a search).
The series are real public ones: Pioneer One (standard), Cowboy Bebop (anime), The Daily Show
(daily), Firefly and Breaking Bad (to delete). The app held both Sonarrs, both Bazarrs and both
qBittorrents as services. Everything was dummy data.

Versions: **4.0.0** is Sonarr 4.0.0.748, **5.0** is Sonarr 5.0.0.3041. Every row names both; a
different split is said in the row. Reads "from the server" are from its API.

#### Results

| Check | 4.0.0 | 5.0 |
|---|---|---|
| **Refresh** metadata of a series, and **rescan** files (status shown: "Metadata refresh: finished", "File rescan: finished") | Pass; `RefreshSeries` and `RescanSeries` ran | Pass; "Scanning Pioneer One" |
| **Search automatically**, series: five releases grabbed (history), downloaded by qBittorrent, imported | Pass | Pass: "Series search completed. 5 reports downloaded." |
| Search automatically, **one episode** (after deleting its file) | Pass: grabbed and imported | Pass: "Episode search completed. 1 reports downloaded." |
| Search automatically, **a season** (after deleting a file) | Pass | Pass: "Season search completed. 1 reports downloaded." |
| **Edit** one series: monitored off, quality profile HD-720p, series type Anime, a tag; read back from the server (and the fields the form does not show were kept on 5.0: season folders, scene numbering, monitor new items, the five translations); then back to Standard and monitored | Pass | Pass |
| Edit **path**: the edit sheet has no path field (monitored, quality profile, series type, season folders, tags), so a path cannot be edited from the app | Not offered | Not offered |
| **Delete** from the series screen, each combination: neither flag (Firefly); exclusion only (Breaking Bad: files stay, the exclusion list holds it); files only (The Daily Show: the series folder is gone, no new exclusion); both (Cowboy Bebop: folder gone, on the exclusion list). Read from the server and from the media folder | Pass, all four | Pass, all four |
| **Delete an episode file** with the file there: the dialog names the path; afterwards the server has `episodeFileDeleted` and the screen says "No file" | Pass | Pass |
| **Queue**: a season pack grabbed from interactive search is six rows with one download; selected two rows and "Remove selected": on 4.0.0 the dialog says "4 other queue entries share a download with this selection and are removed with it"; with "Remove from the download client" (on by default) and "Block this release" (off by default; "Search for a replacement" appears with it, on by default) the six entries were gone and the blocklist held the release; run again for single episodes with the replacement switched off (no new grab) | Pass (both ways: a pack, and single episodes with the replacement off, which grabbed nothing new) | Pass for the pack with block and no replacement, in one selection that mixed a row of 4.0.0 with one of 5.0 (each removed on its own server) |
| **Interactive search**, one episode (ten releases listed, the rejections of each shown) and **a season**, and **grab**: a season pack grabbed as six history rows; an episode grabbed; a rejected release asks "Grab rejected release?" with the server's reasons ("Release is blocklisted" on 4.0.0, "Has same release name as a grabbed and imported release" on 5.0) and "Grab anyway" grabbed it ("Grab accepted") | Pass | Pass |
| **Mark as failed** from Activity, History (the confirmation, then `downloadFailed` and a blocklist entry on the server) | Pass | Pass |
| **Blocklist and unblock**: one entry removed with its button (the confirmation names the service); two entries removed together with "Select" (one of each service in one go); each read back | Pass | Pass |
| **Manual import** of the 30 second file Sonarr holds as "Sample" (waiting to import on 4.0.0 with the warning "One or more episodes expected ... were not imported", import blocked on 5.0): the reasons, the confirmation that says what is deleted, the import ("... reports that the import finished"), the history event | Pass | Pass |
| **Notifications** (all three switches of both services on, permission granted through `pm grant`; the check ran by itself): after the baseline, two imports, one grab marked failed and a health error (qBittorrent stopped) were made | Pass: "Imported" for each of the two releases, "Download needs attention" for the failed one, and two "Server error" notifications with Sonarr's own messages ("Unable to communicate with qB. Name does not resolve ..." and "All download clients are unavailable due to failures"), each with the release's name and the service as sub text; events made before the baseline were not announced | Pass: the same |
| **A slow server** (answers delayed 10 s per chunk, then 40 s): the library says "Refreshing" and "Loading <service>" and then lists the series; at 40 s "Saved data from less than a minute ago" with "The server did not answer ..." and Retry; Retry with the delay gone loaded | Pass | Pass |
| **A cut connection** (the answer cut after half of its first chunk): the same message with Retry; Retry after the proxy passes again loaded | Pass | Pass |
| **Server restart** with the series screen open: saved data and "The server did not answer" with Retry; Retry after the container was up again loaded the series | Pass | Pass |
| **Changed API key** (`config.xml`, restart): the series screen and the Library say "The API key was rejected. Edit the service to correct the API key." with Retry; Services says "API key rejected - The app has stopped trying it ..."; the test of the old key says "The server refused the API key. Copy it again ... If a proxy in front asks for its own sign-in, fill in basic authentication under Advanced."; the new key in the edit form connected, and after Save the Library banner went | Pass (two services, one of them corrected and saved first) | Pass (service corrected and saved) |
| **Proxy: a page instead of data** (an HTML sign-in page): "Got a web page instead ... often a proxy sign-in page" | Pass (the page does not depend on the Sonarr behind it) | Pass |
| **Proxy: a custom header**: "Access refused" (403), then the header added under Advanced: "Connected to Sonarr ..." | Pass | Pass |
| **Proxy: basic authentication and a self-signed certificate**: "Certificate not trusted", the SHA-256 on the review screen compared with `openssl x509 -fingerprint -sha256` (equal), trusted; then "API key rejected" with the proxy hint; basic authentication filled in: connected; saved | Pass | Pass |
| **A private certificate authority imported through the app**: "Certificate not trusted", "Import a certificate authority instead", the file chosen with the system's file chooser, its fingerprint compared with openssl (equal), "Use this authority": connected with no review of the server's own certificate | Pass | Pass |
| **A changed certificate** on a saved service: the Library says "The server's certificate has changed and is not trusted ... Review it in the connection settings", Services says "Certificate changed", the test shows the accepted and the presented SHA-256 (the second equal to openssl's for the new file), "I know why it changed ..." and "Trust the new certificate": connected | Pass, with the trust step | Pass as far as "Certificate changed" on Services (the trust step is the same screen) |
| **Bazarr 1.6.2 linked to this Sonarr**: the Subtitles block on a series ("4 subtitles missing") and an episode ("Missing: en"), "Manage in Bazarr", "Search and download" ("Request sent to Bazarr. It may still be working ..."), **"Search providers"** (below), a subtitle file made by hand: **Synchronize** (the cue times moved in the file), **Delete subtitle** (the file was gone) | Pass | Pass |
| [#226](https://github.com/arr-client/arr-client/issues/226): Bazarr's "Search providers" with no provider reachable | Pass: "The server reported error 500. Try again later or check the server's log." followed by Bazarr's own text, "All providers are throttled" | **Not read**: the search was run on the Subtitles screen of the episode, but the text of the answer was not captured; the second Bazarr is the same 1.6.2 build. The text was read on 4.0.0.748's Bazarr only |
| [#225](https://github.com/arr-client/arr-client/issues/225): add Firefly from Search, "Already added", "Open in <service>", delete the series from its screen, back to the add page | Pass: the page offers "Add" again | Pass |
| Time zones: the air date of Pioneer One episode 2 (airs 2010-06-25 04:00 UTC), the zone set on the device | Asia/Kathmandu (+5:45): "Friday, June 25, 2010, 9:45 AM" | Pacific/Pago_Pago (-11): "Thursday, June 24, 2010, 5:00 PM" |
| **200% text** (`settings put system font_scale 2.0`): home, library grid and list, filters, sort, series (top, middle, bottom), season, episode (and its file), interactive search, queue, history, calendar, wanted, blocklist, services, notifications; screenshots read for three of them (episode, interactive search, queue): nothing clipped, long names wrap or end in an ellipsis; `ui.py audit` found no control without a name or smaller than 48 dp except two buttons cut by the bottom bar | Pass | Pass |
| **Light and dark theme** (`cmd uimode night yes`) at normal text: the same twenty screens: layout unchanged, text and controls readable (a screenshot of the series screen read), no control without a name or under 48 dp except the rows cut by the bottom bar | Pass | Pass |
| **Accessibility tree** (`uiautomator dump`): every tappable node on the screens above has a name; the audit's findings are only partly visible rows at the bottom edge, which are not small controls | Pass | Pass |

The audit and the screenshots were taken with both Sonarrs in one library, so each screen shows rows of
both; a screen that is the series, season or episode of one version was taken for 4.0.0.748 (the
Pioneer One of the service "Sonarr"). Screenshots are not in the repository.

Observations that are not defects: ticking "Block this release" in the queue dialog also ticks "Search
for a replacement" (the dialog says what each does); the queue shows qBittorrent torrents of series
that were deleted in the same run with "Series title mismatch; automatic import is not possible"
(the server's text, from the torrents left in the client); the first 4.0.0.748 interactive search of a
whole anime season takes longer than the app's 2 minutes because Sonarr searches its 26 episodes one
after another (the app then says the server did not answer, as its screen warns it can take 2
minutes).

#### Not run in round 6

- **Libraries of 500 and 1500 series**, and the **update** over v0.1.0-beta.1: ran in round 3
  (build a0026bb) and not repeated; nothing in the Sonarr library code changed in a way these checks
  would see, but they are not evidence for this build.
- Bulk edit of two series at once, and removing a queue entry with "Remove from the download client"
  switched off (the dialog's text was read, the action was not run); round 1 ran the bulk edit on
  4.0.20.3014.
- An answer cut **after the server did the work** (the "outcome unknown" path), a **locked** database
  on the server, concurrent edits from two phones, a time zone with a daylight-saving change on an
  airing day, other languages, other Android versions and the arm64 APK.
- A plain `importPending` entry held live by a real server while the app reads it (round 5 replayed the
  server's payload); a "Health problem" notification for a warning that becomes an error; notifications
  over days.
- The text of "Search providers" on 5.0.0.3041 (#226): see its row.
- A subtitle found and downloaded by Bazarr (no provider was reachable) and Bazarr 1.5.
- The trust step after a changed certificate on 5.0.0.3041 (it ran on 4.0.0.748; the 5.0.0.3041 service
  showed "Certificate changed" on Services).
- The "Needs the owner" list below.

### Round 7: what round 6 did not run, and a decision on what an emulator cannot show

Verdict: **no data loss, no crash, no wrong write, and no new defect**. Every item that round 6
listed as not run and that a person is not needed for was run on a release build of main, on both
versions (the update over the first beta on one: it does not depend on the server). The items that
an emulator cannot show were each either run by a stand-in that is named below or put on the owner's
list with the reason. With that, **Sonarr 4.0.0.748 and Sonarr 5.0.0.3041 are set to "Verified"** in
[the matrix](verification-matrix.md), for what the rounds recorded, and with the owner's list
unchanged in what it claims.

#### What was run

On 2026-12-04 (UTC, about 16:00 to 17:40), a release build (R8, throwaway PKCS12 key made outside the
repository and deleted, x86_64 only) of **66ca825**. It is main after round 6: the app code is that of
767621b, with a test-only change and the round 6 docs. It was built with `--build-name=0.1.0-beta.2
--build-number=10002` (version code 14002) so that it installs over v0.1.0-beta.1 (14001). It ran on an
Android 16 emulator (`google_apis`, Pixel 6, software graphics, no window) with an adb server and an
emulator port of its own and `-s` on every adb call, driven through `adb` and the accessibility tree.
The servers were throwaway podman containers: Sonarr **4.0.0.748** and Sonarr **5.0.0.3041** with a
qBittorrent **4.4.5** each, a Bazarr **1.6.2** linked to the 5.0.0.3041, nginx 1.31.10 with three
listeners (HTTPS with basic authentication and a self-signed certificate; HTTP that answers a sign-in
page unless a cookie is sent, once in front of each Sonarr), a second pair of Sonarrs (4.0.0.748 and
5.0.0.3041, without a download client) whose database got 500 and then 1500 generated series, a
small TCP pass-through, and a fake Torznab indexer (a Python server, not kept) with real `.torrent`
files with a web seed. Everything was dummy data.

Versions: **4.0.0** is Sonarr 4.0.0.748, **5.0** is Sonarr 5.0.0.3041.

#### Results

| Check | 4.0.0 | 5.0 |
|---|---|---|
| **Bulk edit** of two titles of one service (the app says "Only titles of one service can be changed together"): Monitoring "Do not monitor", Tags "Add tags" qa1, "Review changes" (the confirmation lists the change and both titles), "Change 2 titles" | Pass: both series `monitored: false`, tag 1 | Pass: the same |
| **Remove queue entries and keep the download client's copy**: "Remove selected" with "Remove from the download client" unticked (its text changes to "The download stays in the download client. The server stops tracking it."), one 4.0.0 and one 5.0 entry in one selection | Pass: the entry is gone from the server's queue, qBittorrent still holds the torrent (downloading) | Pass: the same |
| **A health warning that becomes an error**, with notifications on for health: a second download client on each Sonarr; one qBittorrent stopped. Sonarr then says `error` "Unable to communicate with qB ..." and, a few minutes later, `warning` "Download clients unavailable due to failures: <client>"; the app's check posted "Server error" and "Server warning" with those texts. The second qBittorrent was stopped: about nine minutes later the warning was replaced by `error` "All download clients are unavailable due to failures", and the next check posted "Server error" with that text | Pass | Pass |
| **500 series, then 1500** (10 episodes each, written into the SQLite file of a stopped Sonarr, a library with cleared cache; `GET series` of 1500 is 3.5 MB): `am start -W` 294 to 351 ms in all four runs; the list on screen by the second poll of the accessibility tree after the tap on Library (3.9 s; one poll costs about 2 s here); a text filter ("Series 0042") 3.3 s with typing; sort by year 7.9 s and a state filter 8.9 s (each is several polls); Home content 2.0 s; "Series 1499" found by the filter. Memory (PSS) 500 series: 113.5 MiB after the load, 108.7 after scrolling; 1500: 144.3 and 113.8 | Pass | Pass (500: 109.7 and 109.5 MiB; 1500: 130.8 and 117.5) |
| **The update over v0.1.0-beta.1**: the release's x86_64 APK (checksum checked against its `SHA256SUMS`), signed again with the throwaway key, set up with a Sonarr 4.0.0.748 service, a qBittorrent 4.4.5 service (user name and password), a second profile and the dark theme; the build above installed over it | Pass: the database file and the three secure-storage files have the same MD5 before and after; both services say "Connected" without being entered again; both profiles and the dark theme are there; the Notifications screen exists | Not applicable: the update does not depend on the server |
| Notification state across the update | Not testable: v0.1.0-beta.1 has no Notifications screen, so there is no state to carry | |
| **A changed certificate, the trust step**: "Certificate changed", the accepted SHA-256 and the presented one (the second equal to openssl's for the new file), "I know why it changed ..." and "Trust the new certificate": connected | Pass (round 6) | Pass |
| **"Search providers"** with Bazarr and no reachable provider: "The server reported error 500. Try again later or check the server's log." followed by "All providers are throttled" ([#226](https://github.com/arr-client/arr-client/issues/226)) | Pass (round 6) | Pass |
| **A sign-in page with a real Sonarr behind the proxy** (nginx answers an HTML page unless the request has the cookie `ok=1`): "Got a web page instead", then the header `Cookie: ok=1` under Advanced: "Connected to Sonarr ..." | Pass | Pass |
| **A plain `importPending` entry held by the server while the app reads**: Sonarr's ffprobe was replaced in the container by a wrapper that sleeps 7 s, so that each import takes longer than the app needs to read; an RSS sync of twelve daily releases; a poll of `GET queue` every 50 ms; as soon as three entries were `importPending` / `ok` / no warning, "Refresh" was tapped in the library and its tiles were read, and the queue was read again at the end. The app read took 3 s | Pass: four plain entries of four in the queue (none importing) and still four at the end of the read; The Daily Show read "Partly downloaded" (its files decide), not "Downloading" | Pass: three of three, still three at the end; The Daily Show (no files) read "Missing" |

An entry that is being imported (`importing`) does count as downloading, as the code says: on 4.0.0.748 a
later read, with one entry importing among the pending ones, showed "Downloading".

#### The decision list

What an emulator and containers cannot show on their own, each with what was done and what is
proposed. The proposal for every item is in the last column; the owner's list at the end has the ones
that stay with a person.

| Item | What ran | Proposal |
|---|---|---|
| **A locked database** | A helper container sharing the Sonarr's config volume took an exclusive SQLite lock for 200 s. A write through the API answered 500 "database is locked" within seconds. In the app, the Monitored switch showed "Saving monitoring" for 45 to 60 s and then "The change may or may not have reached the server. It was not sent again. Check the current state before retrying."; reads kept working (SQLite's write-ahead log). On 4.0.0.748 the state on the server was unchanged when read; on 5.0.0.3041 the write went through once the lock ended, which is why the message says "may or may not" | **In scope, run on both versions.** Pass |
| **An answer cut after the server did the work** | A TCP pass-through let every request reach Sonarr and cut the answer of every write (after half of its first chunk). Toggling Monitored: the server changed, and the app read the record again and said so ("The series is now monitored" on 5.0.0.3041, "The series is no longer monitored" on 4.0.0.748), with the switch showing the server's value | **In scope, run on both versions.** Pass |
| **Two phones editing the same series** | A second client (the API) changed the season folders and the tags while the app's series screen was stale; the app's Monitored toggle then wrote: season folders and tags stayed as the other client set them, only monitoring changed (read back, both versions) | **Out of scope as a second device, in scope as the stand-in.** A second phone adds nothing on the server's side: the app reads the record again before it writes, and the stand-in is the same HTTP API. A person can check it with two phones on one series |
| **A time zone with a daylight-saving change on an airing day** | Not run. The conversion of an air time to the device's zone is the platform's time-zone database, and the dummy data has no episode on a transition day. Fixed offsets of -11 and +5:45 were read in round 6 | **Out of scope**, with the reason. A person can check it with a series that airs on a transition day (for example, set the zone to America/New_York and open a series that airs on a Sunday of the change) |
| **Other languages** | The app has English strings only (`app_en.arb`, `ui_en.arb`); long and non-Latin titles were run at the widget level | **Not applicable** until a translation exists |
| **Real indexers and real releases** | A fake indexer with generated videos was used in every round; the app reads what Sonarr says and never talks to an indexer | **Out of scope**: it is Sonarr's behaviour, and the app reads its answers |
| A physical phone and TalkBack, real subtitle providers, the release-key update path, arm64 and other Android versions | Not run | **Owner's list**, below |

#### The older Not run items, one line each

Items that rounds 1 to 6 listed under "Not run" and that were not put in scope, out of scope or on the
owner's list before. The runs marked "round 7" were made afterwards on the same app code (a build of
the branch of this record, main at 66ca825 plus docs), on 4.0.0.748 with a qBittorrent 4.4.5, an
nginx and a socket that accepts and never answers.

| Item | Where it stands |
|---|---|
| An **expired certificate** | Run (round 7): the review screen says "This certificate has expired." with its dates (valid until Jan 2, 2020); after comparing the SHA-256 with openssl's and trusting it, "Connected to Sonarr 4.0.0.748". The check is made before any Sonarr answers, so it was run once, on 4.0.0.748 |
| A **download stalled or paused in qBittorrent** | Run (round 7): a torrent whose web seed answers 404 reads "qBittorrent: 0% · Stalled" with Sonarr's "Download client warning"; a paused one reads "Paused" on the row and "qBittorrent: 0% · Paused". Version-independent (the state comes from qBittorrent) |
| A **connection accepted and never answered** | Run (round 7): the connection test of a service at such an address says "No answer ... Nothing usable answered at this address" after about 20 s. For a saved service, an answer that stays away is the slow and cut cases of rounds 3 and 6 (30 s limit, saved data and Retry) |
| **Recovery after a server restart without tapping Retry** | Run (round 7): there is none by itself. After Sonarr 4.0.0.748 came back, the library kept "Saved data ... The server did not answer" with Retry for over four minutes, also after leaving the app and coming back. Retry recovers (rounds 3, 6 and 7, both versions), and so does starting the app again. The same on 5.0.0.3041 was not tried: it is the same app code path, which does not depend on the server version. Filed as the low-priority enhancement [#234](https://github.com/arr-client/arr-client/issues/234); the screens are built so that Retry is the way, and nothing is lost |
| **Series fields the app does not show** (`useSceneNumbering`, `monitorNewItems`, season folders, translations) | Run: after an edit of a tag in the app, only `tags` differed on 4.0.0.748 (round 7); on 5.0.0.3041 the same fields were read after an edit in rounds 2 and 6 |
| **Libraries with files, and several services each with hundreds of series** | What ran (round 7): one library of 500 and one of 1500 series on each version, shown together with two small servers whose series had files (so four services in one library at the 1500 size). Files change the per-series statistics in the same list, not its size or shape. **Out of scope**: a person's library of several services with hundreds of series each with files; reason: the app holds the lists in memory and the 1500-series library took 131 to 144 MiB after loading, so the size per series is known, and the cost grows with the number of series, not with the number of services. A person can check it with their own libraries |
| **Adding hundreds of series through the app** | **Out of scope**: the add flow ran per series on both versions in rounds 2 to 7; the cost of many adds is Sonarr's metadata lookup at its source, which the app only waits for. The libraries of 500 and 1500 series were written into Sonarr's database, as in round 3, not added through the app |
| **Language profiles of Sonarr 3** | **Not applicable**: Sonarr 3 is below the minimum and unsupported; the app refuses it (round 1, and #184 in round 4) |
| **Sonarr under load**, **rate limits** and their timing | **Out of scope**: they are Sonarr's and the indexers' behaviour. What the app does when an answer is slow, cut or missing was run in rounds 3, 6 and 7 |
| **Peers and trackers** of a download (a web seed was the source) | **Out of scope**: the app reads the progress that qBittorrent and Sonarr report, and does not talk to peers or trackers |
| **Real-phone frame times** | **Owner's list** (a physical phone). The emulator's frame times of round 3 compare runs and do not stand for a phone |
| **Notifications over days**, and the background check's timing beyond the first one | Covered: delivery at the first check after the switches were turned on (rounds 2 to 7, baseline taken at that check) and the 15 minute rhythm that WorkManager keeps, seen without a forced run over the checks of rounds 4, 5, 6 and 7 (for example, in round 7: switches on 16:54, notifications posted at the checks after about 17:09 and 17:27). **Out of scope for an emulator run** over days: Android's battery limits (Doze, standby buckets) change the timing on a phone; a person can check it by using the app for a few days with the switches on |
| **Bazarr 1.5** | Round 2 ran Bazarr 1.5.3 beside Sonarr 4.0.0.748: the Subtitles block, synchronize and delete (search was sent, no provider reachable). Rounds 2 and 5 to 7 ran 1.6.2 beside 5.0.0.3041 and, in round 6, beside 4.0.0.748. The later lists that say "Bazarr 1.5" mean the minimum of Bazarr's own row, which this record does not verify. Bazarr 1.5 on the final build was not run: **out of scope** for the Sonarr rows (the app's Bazarr calls are the same on 1.5 and 1.6; Bazarr's own row stays unverified) |
| **Time zones**, and a daily series' date as a person reads it | Covered: the air date and Home's "today" at fixed offsets of -11, +5:45, +12:45 and +14 in round 2, and at +5:45 and -11 in round 6; a daily episode shows the day where the network is (see "How Sonarr series are numbered"). **A daylight-saving change on an airing day is out of scope** (see the decision list) |

#### Not run in round 7

- A plain `importPending` entry was read live through a slowed import (a test aid, ffprobe wrapped to
  sleep); a server whose import is slow because of its disk was not tried.
- A subtitle found and downloaded by a real provider, Bazarr 1.5, and notifications over days.
- The "Needs the owner" list below.

### Sonarr: what is left for the owner

Sonarr 4.0.0.748 and Sonarr 5.0.0.3041 are **verified** as of round 7, in the sense of
[the matrix](verification-matrix.md): every in-scope item of rounds 1 to 7 has been run on a release
build, on both versions, with the evidence named in the round's table, and every item that could not
be run is either put to a stand-in (named in "The decision list") or listed here with its reason. The
evidence is from an Android 16 x86_64 emulator, containers and a fake indexer; it is not a run on a
phone, and "verified" claims nothing that this list names.

Needs the owner (a person, a device or a secret that these runs did not have), and not claimed by
anything in this record:

- **A physical phone**, and with it **TalkBack**: the reading order of the Sonarr screens, where the
  focus goes after a dialog or the menu closes, what is announced when a task finishes, and 200% text
  on a device. The widget-level checks, the 200% run on the emulator (round 6) and `uiautomator` names
  are not a run with TalkBack.
- **Real subtitle providers**, and **Bazarr search and download** through the app: no provider was
  reachable from the containers, so no subtitle was ever found or downloaded. Synchronize and delete
  ran on both Bazarrs in round 6 with a subtitle file made by hand.
- **The release-key update path**: installing the APK that the release workflow signs over a
  previous release of the same key. Rounds 3 to 7 used a throwaway key and re-signed beta.1 with it,
  so the signature check itself was not tried.
- **Real-phone frame times**, and **notifications over days** on a phone with its battery limits.
- **A second phone** editing the same series (the stand-in in round 7 was a second client over the
  API), and **a time zone with a daylight-saving change on an airing day**.
- The arm64 and armeabi-v7a APKs, Android versions other than 16 (and 17 in the first gate), and a
  Sonarr behind a publicly trusted certificate or a real reverse proxy of the owner's.

## Sonarr screens built since v0.2.0-beta.1: device checklist (v0.3.0-beta.1)

**Nobody has run this list.** Every box is unchecked and no result is recorded. The screens below
were built and tested at widget level (200% text, light, dark and true black, at 320 dp and 412 dp)
and, for some, against recorded fixtures of Sonarr 4.0.0.748, 4.0.20.3014 and 5.0.0.3041. None of
them has been run on a release build against a real Sonarr, on a phone or with TalkBack. Round 7
above covers the screens of v0.2.0-beta.1 only.

How to run it: a release build of the commit that is tagged, a Sonarr 4.0.20 (and, for the rows
that say so, 4.0.0.748 and 5.0.0.3041) with a few series of mixed state (a continuing show with
a missing episode, an ended show with every file, an anime, a daily show, one with specials, one
unmonitored, one with an episode in the queue) and a root folder with an unmapped folder. Each entry
gives the steps and what should happen. **Light, dark and true black** means: repeat the look in the
three themes (Settings, Theme). **TalkBack** means: swipe through the screen with TalkBack on, and
check that each control has a name, a role and its state, that the reading order follows the screen
and that the focus lands somewhere sensible when a sheet or dialog closes. **200%** means Android's
font size at the largest setting and the display size at the default: nothing is cut off or overlaps,
and every control can still be reached by scrolling. State must always be a word and an icon as well
as a colour. Write the date, device, Android version, Sonarr version and the commit beside a box
when you tick it; leave the box empty if you did not run the step.

Do not read a box here as a result. A step that fails is a new issue, not an edit of this list.

### Calendar, month and week

- [ ] **Month.** Open the calendar, tap **Month**. Expect: a grid of the month that starts on the day
  chosen in Settings; each day with releases shows status markers (icon, colour, count); a summary
  and a chart of releases by day; tapping a day lists its episodes below; **Go to today** and the
  arrows change month. Light, dark and true black: [ ], [ ], [ ]. TalkBack reads each day as its date
  and counts in words: [ ]. 200%: [ ].
- [ ] **Week.** Tap **Week**. Expect: a grid with a row for each show and a column for each day; today
  tinted; **Previous week**, **Next week** and **Go to today** work; a cell opens its episode; with
  **Collapse episodes of one show** on (Calendar options), a cell of several episodes opens the
  series; a daily show is one wide cell, "Daily, 5 episodes", that opens into a cell for each day and
  closes again. Themes: [ ], [ ], [ ]. TalkBack names the show, day, status and markers of a cell: [ ].
  200%: [ ].
- [ ] **Options and legend.** Open **Calendar options**: turn on Show unmonitored episodes, Premieres
  only, a tag; **Reset**. Expect each to change the grid at once and to be kept after leaving and
  coming back. **Legend** lists the six statuses and the markers. The remembered view (Agenda, Month,
  Week, Downloaded) is the one last used, after the app is closed and opened. TalkBack: [ ]. 200%: [ ].

### Sonarr page and dashboard

- [ ] **Dashboard.** Open Sonarr from the services strip at the bottom of Home (Home has no tiles since discovery-first slice 6). Expect: now and next cards, downloading now, new
  for you, this week (counts, sentence and a pair of bars for each day), and the shortcuts. Pull down
  to read again. Switch off the network: the part that fails says so and offers **Retry**, the others
  stay. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

- [ ] **Missing shelf.** With a Sonarr that has aired episodes it does not have, open its page.
  Expect a Missing block after Downloading now with up to 8 red cards (series picture, series,
  SxEy, age, the word Missing), the total, and **See all missing** opening Wanted. Tap **Search**
  under a card: expect a message that Sonarr accepted a search for that episode and the button to
  read Searching meanwhile. Turn third-party artwork off in Settings: expect placeholders. With
  nothing missing the block is not there. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Library

- [ ] **Sort and quick filters.** In Series, open the sort menu: every Sonarr key (title, monitored
  status, network, quality profile, next airing, previous airing, date added, seasons, episode
  progress, episode count, latest season, path, size on disk, rating, tags, year), both directions.
  Expect each poster to show the fact of the key, and series with no value last in both directions.
  Chips All, Monitored, Unmonitored, Continuing, Ended, Missing narrow the list one at a time.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **What is next on a series tile (#811).** In Series, sorted by title, a continuing series with a known
  next episode says "Next: " and its day (or Tomorrow with relative dates on), a continuing series with none
  known says "No next episode known", and an ended series says nothing extra; sort by Next airing and the
  sort fact keeps its own line above it. In **Display options** the switch **Show what is next** is on,
  and turning it off removes the line in Grid, List and Overview. Artwork off shows placeholders. Themes:
  [ ], [ ], [ ]. TalkBack: [ ] (the tile reads the whole date). 200%: [ ] (the line wraps). 300%: [ ].
- [ ] **Filters sheet.** Open **Filters**: network, genre, series type, original language, series
  status, state, monitoring, quality profile, tags. Expect counts on each choice, chips under the
  quick chips, a cross that removes one filter, **Clear filters** when nothing matches, and the filters
  kept after leaving. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Overview and display options.** **Layout**, then Grid, List and Overview. In each, **Display
  options**: poster size, the switches, the detailed progress bar, **Use the defaults**. Expect each
  view to keep its own choices and a series with no network or tags to leave that fact out. The
  search button of an overview card asks first. **Colour key** opens the legend and the library
  summary; the progress bar on a poster reads, for TalkBack, as a percentage with the episode counts.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Fast scroll.** With 30 or more series, drag the handle at the end edge of the grid, list and
  overview, with two or three sort keys (title, year, size). Expect a bubble that follows the sort
  and the library to stop at the first title of the group when you let go; a tap on the handle opens
  the list of groups. TalkBack: the handle reads "Jump to letter" and the increase and decrease
  actions step through the groups. Themes: [ ], [ ], [ ]. 200%: [ ].
- [ ] **Bulk edit.** Select two series in the library, **Edit**: set Monitor new seasons, Series type
  and Use season folders, leaving the rest at **No change**. Expect the confirmation to name the count
  and each change and to say that nothing on disk changes; afterwards Sonarr shows the new values and
  the path of every series is unchanged. Then try to select a series and a movie together and note what the app does: the library keeps a
  selection to one service (see docs/decisions/ and
  [#343](https://github.com/arr-client/arr-client/pull/343)). Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Bulk Monitoring (Season pass).** Select two series, **Monitoring**. Expect the eleven options
  (All episodes, Future episodes, Missing episodes, Existing episodes, Recent episodes, Pilot
  episode, First season, Last season, Monitor specials, Unmonitor specials, None), each with its description, and a confirmation naming the count and the
  option. Choose one that differs from the current state (for example Pilot episode): Sonarr shows the
  episodes monitored as the option says and no path or file changes. With two Sonarr services
  selected, the request goes once to each. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Bulk Rename files.** Select series whose files do not match the naming format, **Rename
  files**. Expect a confirmation that says the server renames files on its own disk in the
  background and the app cannot undo it; nothing is sent before you confirm; afterwards Sonarr has
  renamed the files. Cancel once and check nothing changed. Use a library you can lose. Themes: [ ],
  [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Bulk Delete.** Select two series you can lose, **Delete**. Expect the count of series, of
  episode files and the size; **Delete files** and **Add import list exclusion** off; turning on
  Delete files says in words that files and folders are permanently deleted; the red button off until
  the "I understand" box is ticked, and on again only while it is ticked. Delete with files off:
  the series leave Sonarr and the folders stay. Delete with files on: the folders are gone. Check the
  exclusion list when it was on. Themes: [ ], [ ], [ ]. TalkBack reads the acknowledgement box and
  the disabled button with its reason: [ ]. 200%: [ ].

### Series, seasons, episodes

- [ ] **Series header.** Open a continuing and an ended series. Expect the status chip, the years, the
  previous and next airing (tap to switch between "in 3 days" and the date), **Links** that open the
  browser, **Alternate titles**, **More** on a long plot, **Show more details** with the path shown
  and not editable. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Previous and next series.** Open the library once, then a series in the middle, the first and
  the last. Expect **Previous series** and **Next series** at the bottom of the page, in title order, left out
  at the ends, each opening the neighbour with Back returning to where you came from; a phone that
  never opened the library shows none. Themes: [ ], [ ], [ ]. TalkBack names the series: [ ]. 200%: [ ].
- [ ] **Season cards.** Expect a card per season with progress, state, size, a monitor switch and the
  menu (Search season asks first, Interactive search, Season history, Episodes); **Expand all** and
  **Collapse all**; with the series unmonitored the switches are off and say why. Themes: [ ], [ ],
  [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Episode rows.** Expect Sonarr's order of statuses (Downloading 42%, Grabbed, Downloaded as
  HDTV-720p, To be announced, Not monitored, Missing, Not aired yet), markers, **Cutoff not met**,
  and the optional columns of **Row details**. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Swipe actions.** On a season's episode list swipe a row towards the end of the line: the
  search is sent, as the button does; swipe the other way: monitoring changes, as the switch does;
  the buttons stay. In the wanted lists there is no swipe. TalkBack: the actions menu of a row offers
  search and monitoring (wanted rows ask before monitoring): [ ]. Themes: [ ], [ ], [ ]. 200%: [ ].
- [ ] **Episode page.** Open an episode with a file, one without and an anime. Expect the airing line,
  the monitor switch, the two search buttons, the **File** card with media info (path shown only),
  **History**, **Previous episode** and **Next episode** (left out at the ends), and **Delete file**
  asking first. A 4.0.0.748 server shows fewer lines in the card and no blank ones. Themes: [ ], [ ],
  [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Last searched on the episode page (#809).** Open a monitored episode that is Missing, on Sonarr
  5.0.0.3041 and on 4.0.20.3014: before any search the 5.0 page says "Never searched" (grey, search-off
  icon) and the 4.0 page says nothing; press **Search automatically**, wait for the command to end and
  see the line become "Last searched less than a minute ago" on 5.0 (and on 4.0 only if the server sends
  the time); tap the line for the exact time; turn the server off and pull to refresh: the line adds "as
  last read" and the age of the data. A downloaded episode at its cutoff, an unmonitored one and an
  episode that has not aired show no line; one below its cutoff shows it. Themes: [ ], [ ], [ ].
  TalkBack: [ ] (reads the line and the exact time). 200%: [ ].
- [ ] **Edit and delete a series.** **More**, **Edit series**: change Monitor new seasons and Series
  type, **Save changes**; closing with unsaved changes asks. Expect the folder shown and not
  editable. **Delete series** names the folder, the number of files and their size; **Delete files**
  and **Add import list exclusion** start off. Use a series you can lose. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Manage files.** **Manage episode files** on a series and on a season: tick two files, open
  **Change quality, language or release group**, review and confirm; Sonarr shows the new quality
  and no file on disk is renamed. **Delete selected files** names the files and asks. The info button
  of a file shows the full path. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Rename.** **More**, **Rename files** on a series with files that do not match Sonarr's naming
  format, and **Preview rename** on a season. Expect old and new names with the difference marked
  (not by colour alone), every file ticked, **Rename N files** asking first. After confirming, the
  files are renamed on the server and the screen reads the list again. Change the naming settings on
  the server between the preview and the confirmation: the app says the preview is out of date.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Wanted, Activity, History

- [ ] **Wanted.** Open **Wanted**: tabs Missing and Cutoff unmet; sort (series, air date, last
  searched, both ways) and filter (Monitored, Unmonitored), kept after leaving; "Last searched 3 days
  ago" or "Never searched" on each row; press and hold to select, then **Search selected** (asks, and
  says how many are not released or are downloading), and **Monitor selected** or **Unmonitor
  selected** on the matching filter (asks, files untouched). Themes: [ ], [ ], [ ]. TalkBack: [ ].
  200%: [ ].
- [ ] **Queue sort and filters.** Activity, Queue: sort by each key; filter by status, protocol,
  quality, language and series; **Include unknown series items**. Expect the badge on Activity to
  count entries that need attention and to match the Warning filter. Themes: [ ], [ ], [ ]. TalkBack:
  [ ]. 200%: [ ].
- [ ] **History and blocklist filters.** History chips and **Filters** (quality, language, series);
  the detail sheet of an event; the blocklist filters by series and protocol and **Remove selected**
  asking first. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Blocklist posters (#767).** More, Blocklist: each row shows its series' poster (a placeholder when the
  server sent none); **Select** keeps the poster beside the checkbox and every checkbox stays 48 dp; with
  third-party artwork off only placeholders show. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the poster is not
  read). 200%: [ ].
- [ ] **History and blocklist day headings.** Activity, History and More, Blocklist: Today, Yesterday and
  dated headings, the time alone on each row, an event around midnight under the right day, **Show
  older events** without a repeated heading, relative dates off showing full dates only. Themes: [ ],
  [ ], [ ]. TalkBack: [ ] (heading navigation). 200%: [ ].

### Add, import, discover

- [ ] **Add.** Search by name and by `tvdb:` and a number: the richer result, then **Add** with every
  option (monitoring, series type, season folders, root folder, quality profile, tags, search now).
  Expect the series on the server with those values. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Import existing series.** Put an unmapped folder in a root folder, open **Import existing
  series**, check each state (Matched, Check this match, No match, Already in library), **Change
  match** with a name and with `tvdb:` and a number, tick, **Add N series**. Expect the confirmation
  to say nothing is moved, copied or renamed and the series to point at the folder it was found in;
  then **Retry** after making one fail. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Discover shows, with and without Seerr.** With Seerr linked: the three shelves, **Add** on a
  card (opens the add page) and a tap on the card (opens Seerr). Without Seerr: the screen says it
  needs Seerr and shows nothing else. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Discover without Seerr, and Request.** With no Seerr in the profile the Sonarr page has no
  **Discover shows** shortcut. With one, a card has **Request** (not on a show that says
  **Requested**); it opens the Seerr request form and sends nothing itself. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Discover genres, networks and studios.** On Discover shows pick a genre chip, then a network
  chip: each opens one shelf of that genre or network above the others, the chosen chip shows a
  check mark, and picking it again closes the shelf. On Discover movies the chips are genres and
  studios. With Seerr unreachable the strip says the genres could not be loaded and **Retry** reads
  them again. Nothing is sent but reads. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Import lists.** **Import lists** on the Sonarr page lists each list with **Adds
  automatically** or **Does not add automatically**, its source, monitoring, search, series type,
  season folders and root folder; with no list it says so; nothing on it changes a list. Themes:
  [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Continuing and Ended on series tiles.** Grid, list and overview each show **Continuing**,
  **Ended**, **Upcoming** or **Deleted** under the state, and TalkBack reads "Series status". Themes:
  [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Statistics, status, system, commands, settings

- [ ] **Statistics.** Totals, activity over 7, 30 and 90 days, library composition, **Show as table**
  on each chart. Expect the numbers to agree with Sonarr's own System and library pages. Themes:
  [ ], [ ], [ ]. TalkBack reads the table row by row: [ ]. 200%: [ ].
- [ ] **Statistics: Most missing.** After the episodes chart, a card of up to ten monitored series, the
  most missing episodes first. Expect each row to show the poster (a placeholder while third-party
  artwork is off), the title, "N episodes missing" in red with the Missing icon and a bar, a tap to open
  the series, and a line under the card that counts the other series that miss episodes and the missing
  episodes of unmonitored series. The counts agree with **Missing** in the episodes chart. With the
  phone offline after a first read, the card says the figures are saved and how old they are; with every
  episode downloaded there is no card. Themes: [ ], [ ], [ ]. TalkBack reads each row as the title and
  the count and says it opens the series: [ ]. 200%: [ ].
- [ ] **Status, scheduled tasks, updates, events.** The five blocks of Status (health, disk space,
  root folders, running now, about) read on their own; **More about this server** opens Scheduled
  tasks, Updates and Events. Expect a failing block to say so and offer **Retry**, events to be
  filtered and to load 50 at a time, **Copy** on an event, and no control that changes the server.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Server commands.** **Update all**, **RSS sync**, **Search all missing**, each asking first.
  Expect the message started, already running, failed or outcome unknown; the state shown as a word
  and an icon; the button off while the command is queued or running (also when Sonarr's own web page
  started it); the same command not sent twice. Use a small library: Search all missing and Update
  all load the server. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Display preferences.** Settings, Dates and times: Relative dates off (episode row, episode
  page and series header show the full date), Time format 12 and 24 hour (episode times, calendar,
  history, events), First day of the week (month, week and the dashboard week start on it); each
  applies at once. Export, then import on a clean install: the choices are back at their defaults.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

The checks above are the widget-level and fixture-level claims of the pull requests, turned into
steps. What a person must also do, and what is still missing, is in "Sonarr: what is left for the
owner" above.

## Radarr against real servers

Verdict of round 1: **no data loss, no crash, no wrong write found**. One known wrong label was
confirmed on both versions ([#235](https://github.com/arr-client/arr-client/issues/235): a movie whose
finished download Radarr will not import reads "Downloading"), and one cosmetic finding is new
([#242](https://github.com/arr-client/arr-client/issues/242)). Radarr stays **partly verified**: the
list under "Not run in round 1" is long, and the matrix does not call a row verified before a later
round has run it or put it to a stand-in.

Date: 2026-12-04, about 22:00 to 23:00 UTC (the container clock; the emulator was in GMT). Build: a
release build (R8, signed with a throwaway key that was deleted afterwards, x86_64 only, `flutter
build apk --release --target-platform android-x64 --split-per-abi`) of **e73e34e** (main) on an Android
16 emulator (`google_apis`, Pixel 6, its own adb server), driven through `adb` and the accessibility
tree (`tool/release_gate/ui.py`). The servers were throwaway containers:

- **5.6** is Radarr **5.6.0.8846** (`lscr.io/linuxserver/radarr:5.6.0.8846-ls224`, built 2024-05-14),
  the minimum the app enforces (the first with the wanted lists).
- **7.0** is Radarr **7.0.3.10918** (`7.0.3.10918-ls329`), the newest stable of the dev stack and the
  version the app was tested with. No beta or develop build was tried: the newest nightly tag at the
  time was 7.1.1 and it is **not run**.
- **qB 4.4** is qBittorrent 4.4.5 (`4.4.5-r3-ls230`), one for each Radarr (a torrent has one hash, so
  two Radarrs cannot share one client), **Bazarr** is 1.6.2 (linked to 5.6 only), nginx 1.31.10 as a
  fake Torznab indexer and as the HTTPS, login-page, header and basic-authentication proxies.

The movies are real public ones with their metadata from Radarr's own source and no media: Night of
the Living Dead, Nosferatu, Metropolis, A Trip to the Moon, Plan 9 from Outer Space, Big Buck Bunny,
Sintel, Charade, and Avengers: Doomsday (announced, so "Unreleased"). The app showed both Radarrs in one
library; a third entry, "Radarr TLS", was 5.6 again behind the HTTPS proxy. Three ways to make what the
stack cannot make by itself, none kept:

- **Releases**: a fake Torznab indexer (nginx, five made-up releases for each movie: 1080p, 720p, 2160p,
  German 1080p, 480p, with real `.torrent` files), a custom format "Gate group" with score 150 on
  three profiles, and `.torrent` files of two generated videos (130 s and 95 minutes, x264, 160x120)
  that sit in the shared downloads folder, so qBittorrent has them complete at once.
- **Import blocked, manual import**: the 130 s video, which Radarr 5.6 and 7.0 both hold as "Waiting to
  import" with the reason "Sample". The 95 minute one imported by itself.
- **Stalled downloads**: torrents of random hashes with no source ("The download is stalled with no
  connections").

### Results

Dates are UTC. Every action below was read back from the server unless it says otherwise.

| Story | Check | Versions | Result |
|---|---|---|---|
| 1 | Connect with the API key; wrong key; a closed port; the address of qBittorrent | 5.6 (all four) | Pass: "Connected to Radarr 5.6.0.8846"; "API key rejected" with the hint about the proxy; "No answer"; "Not a Radarr server" |
| 1 | Connect with the API key | 7.0 | Pass: "Connected to Radarr 7.0.3.10918", no newer-version note (it is the tested version) |
| 1 | HTTPS under a sub-path, self-signed certificate: refused, reviewed (the fingerprint was compared with `openssl x509 -fingerprint`), trusted, saved | 5.6 | Pass |
| 1 | The server presents another certificate: "Certificate changed", old and new fingerprint shown (both matched `openssl`), "I know why it changed", trusted, saved | 5.6 | Pass |
| 1 | A proxy with a sign-in page; a proxy that needs a header (403, then the header given); a proxy with basic authentication and the header ("API key rejected" with the hint, then both given) | sign-in page and basic authentication on 5.6, header on 7.0 | Pass: "Got a web page instead"; "Access refused"; connected |
| 2 | Library: list and grid, state labels Missing, Unmonitored, Unreleased, Downloading, Downloaded; the Missing filter (5 of 9 movies, as the server has them); sort by year (descending) and by size on disk; the title filter; one service chip | 5.6 for the filters; both for the labels | Pass, apart from [#235](https://github.com/arr-client/arr-client/issues/235) |
| 2 | A finished download that Radarr will not import ("Waiting to import", reason Sample) reads "Downloading" in the library | 5.6, 7.0 | **Finding** [#235](https://github.com/arr-client/arr-client/issues/235) (existing, confirmed) |
| 2 | Movie screen of a movie with no file, and with a file (quality, size, languages, video and audio codecs, path), its history, the cast and crew | 5.6, 7.0 | Pass. The screen does not show tags or the minimum availability; they are in the edit sheet |
| 2 | Monitored switch of the movie screen, both ways | 5.6 | Pass: `monitored` false, then true on the server |
| 2 | Search automatically from the movie screen | 5.6 | Pass: `MoviesSearch`; the screen said "Completed search for 1 movies. 1 reports downloaded." |
| 2 | Edit one movie: quality profile, minimum availability, a tag, then every field of the movie compared with the one read before | 5.6 (Charade), 7.0 (Metropolis, with the switch of the edit sheet) | Pass: only those fields changed; on 7.0 the server also moved `releaseDate`, which it derives from the minimum availability. The sheet has no path field |
| 2 | Edit two movies at once (quality profile, add a tag) | 7.0 | Pass |
| 2 | Delete a movie: files only, exclusion only, both, neither | files only on 5.6 (the folder was gone, no exclusion); exclusion only on 5.6 and 7.0; both on 5.6 (Sintel) and 7.0 (Metropolis); neither on 5.6 and 7.0 | Pass; the exclusion list and the folder were read back |
| 2 | Delete the file of a movie (the movie stays, the file and folder content gone) | 7.0 | Pass |
| 3 | Search by title, by `tmdb:ID` and by `imdb:ID`; "Already added" with "Open in" for each service that has it; add with a second root folder, quality profile HD-720p, monitor "Movie and collection", minimum availability "In cinemas", a tag | 5.6 (search, add, tmdb), 7.0 (imdb:, "Already added") | Pass: path under the second folder, profile 3, `inCinemas`, tag 1 |
| 3 | Add with "Search for it now" off and on | 5.6 | Pass: no search with it off; `ReleaseSearchService: Searching indexers` with it on. The switch starts on and keeps the last position |
| 3 | Add of a movie that is on the exclusion list, with the preselected options | 7.0 | Pass |
| 3 | The sheet is open, the movie is added elsewhere, then "Add" | 5.6 | Pass: "Radarr min already has Big Buck Bunny" and "Open in Radarr min" |
| 4 | Interactive search: 40 releases from one indexer, size, age, quality, languages, seeders, leechers, score (150 on 7.0 with the custom format; 0 on 5.6, searched before the format existed), rejections ("Quality for release in queue already meets cutoff", "English is wanted, but found German", "Unknown Movie" for other movies' releases); sort by server ranking, score, seeders, size, age, title; filters by protocol, indexer, quality, language and "Hide releases that need confirmation" (the sheet) | 5.6 (list, rejection, grab), 7.0 (list, score, sort, filters) | Pass. The filters sheet was opened on 7.0 and not applied |
| 4 | Grab of a rejected release: the reasons are repeated, "Grab anyway", `grabbed` in the history | 5.6 | Pass |
| 4 | Queue: rows with percentage and remaining size, "Download client warning" with the server's reason, "Queued", "Waiting to import" with the reason "Sample"; the queue entry screen | 5.6, 7.0 | Pass |
| 4 | Manual import of the file Radarr would not import (reason Sample, confirmation, "accepted the import", "reports that the import finished"), then the file on the server | 5.6, 7.0 | Pass |
| 4 | Remove two entries with "remove from the download client" and "block": the blocklist has both, qBittorrent no longer has the torrents | 5.6 | Pass |
| 4 | Remove two entries with the client's copy kept and no block | 7.0 | Pass: the torrents stayed in qBittorrent, nothing was blocked |
| 4 | History: Grabbed, Imported, Download failed with the message and the release group; "Mark as failed" (confirmation, blocklist entry) | 5.6, 7.0 | Pass |
| 4 | Blocklist: three entries, remove one with the confirmation | 5.6 | Pass |
| 4 | Wanted, Missing and Cutoff unmet (the movie with a 480p file under a 720p cutoff); "Search" for one movie; the "Search all" confirmation | 5.6 (Missing, Search one, Cutoff unmet list), 7.0 (Cutoff unmet list, "Search all" confirmation, cancelled) | Pass: one `MoviesSearch` for each tap, and "Radarr min accepted a search for Charade." |
| 4 | Calendar and Home's "Coming up": the release of Avengers: Doomsday, "In cinemas", 2026-12-16, from each service; "Downloaded today" | 5.6, 7.0 | Pass for the cinema date. No digital or physical release fell in the window (not run) |
| 5 | Home: health ("New update is available" on 5.6) and disk space | 5.6, 7.0 | Pass |
| 10 | Notifications, three kinds on both versions, from the WorkManager checks (at 22:36 and 22:51) for what was made after the switches were turned on: "Imported" (7.0, a manual import), "Download needs attention" (5.6 and 7.0, a grab marked failed through the API), "Server error" for the download client stopped (5.6: the sentences of the server; 7.0 as in the next row) | 5.6, 7.0 | Pass |
| 10 | The text of a 7.0.3 health check is the key `DownloadClientStatusCheckAllClientMessage` | 7.0 | **Finding** [#242](https://github.com/arr-client/arr-client/issues/242), cosmetic: Radarr 7.0.3 sends the key, 5.6.0.8846 sent "All download clients are unavailable due to failures" |
| 10 | Bazarr 1.6.2 linked to 5.6: the Subtitles block on a movie ("Missing: en", "Manage in Bazarr"); "Search and download en" ("Request sent to Bazarr"); "Search providers" (error 500 with the reason "All providers are throttled" shown); "Synchronize" (the cue times of the made-up file moved: the first cue from 1.000 s to 0.019 s); "Delete subtitle" (the file gone); the chooser of linked services offers 5.6 and 7.0 | 5.6 (Bazarr), 7.0 (the chooser only) | Pass. No provider was reachable, so no subtitle was found; the subtitle was a made-up file |
| 11 | The server stopped: "Saved data from N minutes ago", "The server did not answer", the switch and the actions disabled, Retry; started again, Retry recovers | 7.0 | Pass |
| 11 | The server paused (a stall): the library said "did not answer" with the saved data after about 30 s | 5.6 | Pass |
| 11 | The API key changed on the server and the server restarted: "The API key was rejected. Edit the service to correct the API key", Services says "API key rejected", the app stopped trying; the key corrected in the form, "Connected" | 5.6 (and "Radarr TLS", the same server behind the proxy) | Pass |
| 12 | 200% text (font scale 2.0): the library, a movie screen and the edit sheet; `ui.py audit` for unnamed or small controls | 7.0 | Pass: no overflow, "no findings" |

Not a finding, but seen: the fake indexer ignores the search query and always answers with the
releases of every movie, so Radarr 5.6.0.8846 and 7.0.3.10918 listed those of other movies with the
rejection "Unknown Movie" (40 of 40 releases). That is an artifact of the fake indexer: a real indexer
filters by the query. The app shows what the server sends. The queue of a Radarr keeps the entries of movies that were
deleted from it, and the app lists them.

Defects of this round, ranked (data loss, wrong data, crash, missing feature, cosmetic):

1. **Wrong data (minor)**, [#235](https://github.com/arr-client/arr-client/issues/235) (filed before
   the run, from the code, confirmed on 5.6.0.8846 and 7.0.3.10918): a movie with a finished download
   that Radarr will not import reads "Downloading" and has no "Needs attention" state or filter.
2. **Missing feature**, [#236](https://github.com/arr-client/arr-client/issues/236) (filed before the
   run, not a run finding): the contract fixtures are of 7.0.3 only, so nothing but this record covers
   5.6.
3. **Missing feature**, [#237](https://github.com/arr-client/arr-client/issues/237) (filed before the
   run): the movie screen has no widget-level accessibility check. The 200% run above is on an
   emulator only.
4. **Cosmetic**, [#242](https://github.com/arr-client/arr-client/issues/242): the key text of a 7.0.3
   health check.

### Not run in round 1

- **Movie actions**: "Refresh metadata" and "Rescan files" from the movie menu; the monitored switch of the
  movie screen on 7.0 (the edit sheet's switch ran on 7.0); "Search automatically" on 7.0; the library's other filters (monitoring, quality profile, tag)
  and sorts on 7.0, and "Date added".
- **Release checks of the search**: a release with a custom-format score other than 150 or a language
  other than English and German; a real indexer; an interactive search on a movie that Radarr 7.0 has
  a file for.
- **Bulk edit** of monitoring and removing a tag (only the quality profile and adding a tag ran, on
  7.0 only); Wanted "search several" (selected items; one ran, and "search all" only to its confirmation).
- **Home**: the earlier days of "Downloaded today" and "Recently added" (only today's list ran).
- **On 5.6, not run**: the bulk edit, the delete of a movie's file,
  the edit sheet's monitored switch and the Cutoff unmet "Search all"
  confirmation: these ran on 7.0 only (Home's "Downloaded today" rows were seen on both).
- **Changes made elsewhere and refusals** (audit items US2-6, US5-8, US5-1, US4-3): a movie deleted
  on the server while the app shows it (the app says so and leaves the list); a movie changed
  elsewhere meanwhile, then an edit from a stale screen (only the changed fields applied); the
  monitoring switch reverting, with the server's reason, when the server refuses it; grabbing a
  delayed queue item ("grab now").
- **Collections**: the app has no collection screen (only the monitor option "Movie and collection",
  which the server accepted; the collection's own state was not read back).
- **The calendar's digital and physical releases**: no movie of the run had one in the window.
- **Queue and history**: "Import blocked" (an entry that Radarr itself marks `importBlocked`; this run
  produced "Waiting to import" with a warning), "Remove" with the client's copy kept and block together,
  "Search for a replacement", and the history's "Mark as failed" of an imported release.
- **Notifications**: the "Health problem" for a warning that becomes an error; an event summary above
  five events; notifications over days. "Imported" was seen on 7.0 only, "Download needs attention" and
  "Server error" on both.
- **Failures**: an answer cut in the middle, a slow (10 and 40 s) answer, a locked database, and an
  expired certificate; a restart without a changed key; a changed key on 7.0; the server paused on 7.0.
- **Scale and platform**: libraries of 500 and 1500 movies, the dark theme, TalkBack, other time zones,
  the update over v0.1.0-beta.1, a physical phone, other Android versions, the arm64 APK.
- **Bazarr** with 7.0: only the chooser was seen. A real provider.
- **Other versions**: a Radarr between 5.6 and 7.0, and Radarr 7.1.x (nightly) and develop.
- **Interactive search language, "Unknown" language and the movie's original language**, beyond the
  rejection "Original Language (English) is wanted, but found German" seen on 7.0.

What only a person or a device can check (a physical phone, TalkBack, real indexers and providers,
the release-key update path) is, as for Sonarr, not claimed by anything in this section
([the list](#sonarr-what-is-left-for-the-owner)).

### Round 2: the adapters of the new Radarr work against real servers

Verdict of round 2: **no defect found, no issue opened**. The work merged since round 1 that this round
could reach without a device (the movie file card #394, the movie bulk actions #395, the queue state
rule and Wanted of #400, the library filters of #390) read and wrote as designed on Radarr 5.6.0.8846
and 7.0.3.10918, and the lookup facts of the queued #401 mirrored the server's records on both. Round
1's [#235](https://github.com/arr-client/arr-client/issues/235) (a finished download Radarr will not
import read "Downloading") is gone on both versions. Radarr stays **partly verified**: this round ran
no release build, no screen and no device.

Date: 2026-12-07, from about 10:40 UTC (the container clock). **How it differs from round 1**: no
emulator and no APK. The app's own code ran in a throwaway Dart test (not committed) against live
containers: the app's real HTTP client (`InstanceHttpClient`, the `X-Api-Key` header) behind the
module's allow-list client, into the real `RadarrLibraryAdapter` (reads, `LibraryBulk`),
`RadarrFiles`, `RadarrWantedAdapter`, `RadarrQueueAdapter`, `RadarrLookupAdapter` and the module's
`probe`. Every result below was read back from the server by a separate plain request, not from the
adapter's own answer, unless it says otherwise. Code under test: main at **a7332ae1** (it holds #394,
#395, #400 and #390), plus, for the lookup rows only, the two library files of #401 at its head
**b4b8b08e** laid over it for the run and removed again (#401 was not merged). #402 (Seerr's discover
chips, merged while this round ran) is not Radarr and was not exercised.

Servers, all throwaway: Radarr **5.6.0.8846** (`lscr.io/linuxserver/radarr:5.6.0.8846-ls224`) and
**7.0.3.10918** (`7.0.3.10918-ls329`), one qBittorrent 4.4.5 (`4.4.5-r3-ls230`) for both (each Radarr
with its own category and its own torrents), and nginx 1.31.10 serving made-up `.torrent` files.
Containers, volumes, the network and the qBittorrent image were removed afterwards. The movies were the
real public ones of round 1 (Nosferatu, Metropolis, Big Buck Bunny, Charade, Night of the Living Dead,
Avengers: Doomsday as "Unreleased") with metadata from Radarr's own source; their files were 2-byte
stand-ins named like releases, so there is no media info on any file. Releases were made with
`release/push` (made-up torrents that nobody seeds, and one with payload already in the downloads
folder). Radarr's quality profile "HD-1080p" was given upgrades and "Any" language for the grab of an
upgrade.

| Item | Check | Versions | Result |
|---|---|---|---|
| #394 File card | The card's reads of `GET moviefile` for a file: quality and its revision, size, languages, release group, cutoff flag, path, relative path, date added, score | 5.6, 7.0 | Pass: quality, path, relative path, size and the cutoff flag equal the server's record (a 720p file under a 1080p profile reads Below cutoff) |
| #394 | The qualities and languages offered: 30 qualities on both, 46 languages on 5.6 and 59 on 7.0, none below id 0 | 5.6, 7.0 | Pass |
| #394 | One change of quality (Bluray-1080p), language (German) and release group: `PUT moviefile/editor` with `movieFileIds` and exactly those three fields | 5.6 (202), 7.0 (200) | Pass: all three read back; path, relative path, scene name and size unchanged |
| #394 | A change of the release group alone: only `movieFileIds` and `releaseGroup` were sent | 5.6 (202), 7.0 (200) | Pass: quality and languages unchanged |
| #394 | `PUT moviefile/bulk` (a probe with an empty list, never sent by the app) | 5.6, 7.0 | 5.6: 404, the route is absent. 7.0: 500 "Sequence contains no elements", so the route exists. The app does not use it |
| #394 | `PUT moviefile/editor` with no ids, and with an id that no file has: 500 on both versions; `DELETE moviefile/99999`: 404 on both | 5.6, 7.0 | Seen. The app shows the 500 as a server error and re-reads the file before every write, so the stale case does not arise from the card |
| #395 Bulk | Monitoring off and on for two movies: `PUT movie/editor` with `movieIds` and `monitored` | 5.6 (202), 7.0 (200) | Pass: both movies changed and changed back; two other movies, the quality profile, tags and path of the changed ones untouched |
| #395 | Rename files for two movies (Radarr's "rename movies" setting turned on first): `POST command` `RenameMovie` with `movieIds` | 5.6 (201), 7.0 (201) | Pass: the command completed ("All movie files renamed for Charade" on 5.6, "1 movie files renamed for Charade" on 7.0), the file names changed on the server and on disk |
| #395 | Delete one movie with the import exclusion and no files: `DELETE movie/editor` with `movieIds`, `deleteFiles`, `addImportExclusion` | 5.6, 7.0 (200 on both) | Pass: the movie is gone, the app dropped only that movie from its saved list, the exclusion exists. **Seen**: on 5.6 the exclusion shows about one second after the 200 (a read at once found none; a second experiment on a fresh movie showed it after 1 s), on 7.0 at once. Not an app defect: the app does not read exclusions after a delete |
| #395 | Delete three movies with `deleteFiles` true and no exclusion, one of them with a file | 5.6, 7.0 (200 on both) | Pass: all three gone, the other two movies kept, the file and its folder gone from disk, no exclusion added for them (5.6's list also held one exclusion from a separate experiment, noted above) |
| #395 | Delete of an id the server does not know: `DELETE movie/editor` | 5.6, 7.0 | 500 on both; the app returns a server error (it does not take the 404 of a single delete for "gone") |
| #400 Queue/state | A download stalled with no connections (status `warning`, tracked `downloading`, `errorMessage` "The download is stalled with no connections", no `statusMessages`) of a movie with no file | 5.6, 7.0 | Pass: the movie reads Needs attention in the library, on its own read, and in Wanted. This is the case of round 1's #235 turned the right way round |
| #400 | A finished download Radarr will not import (status `completed`, tracked `importPending` with `trackedDownloadStatus` `warning`, reason "Unable to determine if file is a sample"; 5.6 adds "One or more movies expected in this release were not imported or missing") | 5.6, 7.0 | Pass: Needs attention; the list state equals the single-movie state |
| #400 | A paused download (status `paused`, tracked `downloading`, no message) of a movie that has a file (an upgrade), which is also in Cutoff unmet | 5.6, 7.0 | Pass: Downloading in the library and in Wanted's Cutoff unmet; the unmonitored and unreleased states of the other movies unchanged |
| #400 | The queue entry of a deleted movie: it stays in Radarr with no movie id (5.6: `importPending`, 7.0: `importBlocked`), and is not shown against any other movie | 5.6, 7.0 | Seen, as in round 1 |
| #400 Wanted | Missing and Cutoff unmet: every order the app offers on that version (title, in cinemas, digital release, physical release, and "date added" on 5.6 or "last search" on 7.0), each ascending and descending, against the server's own answer for the same query | 5.6 (5 orders), 7.0 (5 orders) | Pass: the same movies in the same order in all 40 lists. The lists were short (three missing, two under the cutoff), so a tie could hide a wrong order |
| #400 | Wanted with unmonitored movies included, and the missing count | 5.6, 7.0 | Pass: empty list as on the server (every movie was monitored); the count was 3 and the server's |
| #390 Filters | For each of six movies: year, root folder, added bucket, genres, studio, certification, original language and release status as facets; the four quick filters (Missing, Downloaded, Released, Wanted) against the server's flags; the words searched (title, 3 to 34 alternate titles) and ids (TMDb and IMDb) | 5.6, 7.0 | Pass: every facet equals the record (the root folder is the folder the path starts with), the quick filters agree on all six movies on both versions, an alternate title of Nosferatu is among the searchable words |
| #401 Lookup facts (head b4b8b08e, not merged) | Eight searches by title, `tmdb:` and `imdb:` (24 results, the first three of each read, 13 in all): runtime, studio, certification, genres, release status, rating with its source, info link; "Already added" with its ref kept after `find` | 5.6, 7.0 | Pass: all facts equal the server's record. An empty studio or a zero runtime reads as not given; IMDb preferred, TMDb when it is the only one (10.0 for an announced entry), none when the only rating is 0; Trakt, which 7.0 adds, is not chosen; a movie announced but not released reads Announced. Without #401 (main) a candidate has none of these facts |

Not a finding, but seen: the paused torrent kept the stalled message in Radarr's queue for about a
minute after qBittorrent paused it, until the monitored downloads were refreshed; the app shows what the
server's queue says. A Wanted page carries no total (the app does not keep `totalRecords`); nothing in
the lists above needed it.

Defects of this round: none. The other defects of round 1 ([#236](https://github.com/arr-client/arr-client/issues/236),
[#237](https://github.com/arr-client/arr-client/issues/237), [#242](https://github.com/arr-client/arr-client/issues/242))
were fixed and closed after round 1 and were not re-checked in round 2 (the 7.0.3 health text of #242 was not run).

#### Not run in round 2

- **Every screen, the release build and any device**: this round ran adapters, not widgets. The file
  card, the bulk dialogs, the tile states and the lookup tile lines were not looked at, and neither was
  anything at 200% text, in the dark theme or with TalkBack.
- **#394**: the file card's media details (video, audio, bit depth, dynamic range, subtitles, run time,
  custom format names), because the files were stand-ins with no media info; a Proper or Repack revision
  kept by an edit (the files were revision 1, so "kept" was only seen for revision 1); the delete of a
  file from the card; a lost answer (`OutcomeUnknown`); the file history button.
- **#395**: a delete with the files kept for a movie that has a file; a selection that mixes services or
  kinds; the busy and refusal paths of the dialogs; the monitoring dialog's wording.
- **#400**: a queue entry Radarr marks `importBlocked` or `failed` for a movie that still exists (the
  only `importBlocked` seen belonged to a deleted movie), `failedPending`, an `importPending` entry with
  no warning, and a movie with two entries at once (a transfer beside a blocked entry: the ranking is
  covered by unit tests only); the percentage and the Search button of a tile; the header; a download
  that actually transfers (the torrents had no source).
- **#390**: saved filters (local only), the Filters sheet, search in the app's box, the added buckets
  other than "last 7 days", the rating and runtime sorts, a library of any size.
- **#401**: the lookup tile in the search screen; a Radarr search result for a movie that Radarr 5.6 or
  7.0 gives no studio, runtime or rating and no other source than TMDb beyond the ones seen.
- **#402**: Seerr's discover chips (not Radarr; no Seerr was started).
- Everything in "Not run in round 1" that this list does not name, including Radarr 7.1 and develop.

## Radarr screens built since round 1: device checklist

**Nobody has run this list.** Every box is unchecked and no result is recorded. The screens below were
built after round 1 (a release build of e73e34e) and tested at widget level (200% text, light, dark and
true black, at 320 dp and 412 dp) and against recorded fixtures of Radarr 5.6.0.8846 and 7.0.3.10918.
None of them has been run on a release build against a real Radarr, on a phone or with TalkBack. What
Radarr offers and what is missing is in [radarr-parity.md](product/radarr-parity.md).

How to run it: a release build of the commit that is tagged, a Radarr 7.0.3 and a Radarr 5.6.0.8846
with a few movies of mixed state (one downloaded, one missing and released, one not out yet, one
unmonitored, one in the queue, one whose download Radarr will not import, one in a collection, one with
a tag, one with only an in cinemas date) and a root folder with an unmapped folder. The steps and the
words for **Light, dark and true black**, **TalkBack** and **200%** are those of the Sonarr checklist
above. State must always be a word and an icon as well as a colour. Write the date, device, Android
version, Radarr version and the commit beside a box when you tick it; leave the box empty if you did not
run the step.

Do not read a box here as a result. A step that fails is a new issue, not an edit of this list.

### Radarr: what is left to run

All 40 steps below are unchecked. On a phone, with a release build of the tagged commit, a Radarr 7.0.3
and a Radarr 5.6.0.8846, the order that covers the most with the fewest steps is:

1. **Dashboard**, **Shortcuts** and **Missing shelf**, then **Needs attention** (one movie whose download Radarr will not
   import), then **Movie queue** with a download that transfers.
2. **Layouts and display options**, **Ordering**, **Quick filters and facets**, **Movies below the
   cutoff**, **Live progress and Search**.
3. **Header and facts**, **Last searched on the movie page**, **Previous and next movie**, **Movie file card**, **Rename files**.
4. **Selection** and **Selection actions**, then **Delete** on a movie you can lose.
5. **Wanted**, **Wanted dates and calendar posters**, **History and blocklist filters**, **History and
   blocklist posters**, **Calendar
   options** (on 5.6 and on 7.0.3, for the Wanted sort keys).
6. **Statistics**, **Status, scheduled tasks, updates, events**, **Server commands**.
7. **Import existing movies**, **Import lists**, **Discover movies** (with a Seerr), **Facts on a movie
   result**.
8. **Collections**, **Monitor a collection**, **Add the missing movies** (on a collection you can lose),
   **Extra files**.
9. **TalkBack** and **200%** on every step that names them, once, on the phone.

The steps that only a real server can answer, and that no widget test stands in for, are **Selection
actions**, **Rename files**, **Movie file card** (the change), **Server commands** and **Delete**.

### Radarr page and dashboard

- [ ] **Dashboard.** Open Radarr from the services strip at the bottom of Home (Home has no tiles since discovery-first slice 6). Expect, from the top: Needs attention (only when
  something needs it, with a count of server errors that opens Status), Upcoming releases (a card for
  each of in cinemas, digital and physical), Downloading now, Recently added, This week (counts, a
  sentence, a bar split by state, a pair of bars for each day), Your movies, then Missing movies and
  Downloading. A movie that is not out yet reads Unreleased, never Missing. Pull down to read again.
  Switch off the network: the part that fails says so and offers **Retry**, the others stay. Themes:
  [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Shortcuts.** Library, Calendar, History, Search and add, **Status**, **Statistics** and **Server
  commands** each open their screen; a service without Seerr offers no Discover.
- [ ] **Missing shelf.** With a Radarr that has released movies it does not have, open its page. Expect a
  Missing block after Downloading now with up to 8 red cards (portrait poster, "Title (year)", "Released"
  and the year, the word Missing), the total, and **See all missing** opening Wanted. Tap **Search** under
  a card: expect a message that Radarr accepted a search for that movie and the button to read Searching
  meanwhile. Turn third-party artwork off in Settings: expect placeholders. With nothing missing the block
  is not there. Check on 5.6.0.8846 and 7.0.3.10918. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Movie page download.** With no qBittorrent in the profile, open a movie that is downloading: an
  **In the queue** card shows a purple border, the Downloading word and icon, the bar, the percent, size
  left, time left, quality and client, and **Open in queue** opens that entry. Open a movie whose
  import is blocked and one that failed: the card is orange with a warning icon or red with an error
  icon, with the word Warning or Error and the first message the server gives. A movie in no queue shows
  no card. Switch off the network on a fresh visit: the card says the queue could not be read and offers
  **Retry**, never that nothing is downloading. Artwork off: no picture is requested. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].

### Library

- [ ] **Layouts and display options.** Grid, List and Overview; in each, the display options (year,
  runtime, rating, certification, release dates) apply at once and are kept after leaving. The colour key
  names every state. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Ordering.** The sort menu offers title, monitored status, added, year, size, rating, runtime, in
  cinemas, digital release, physical release, quality profile, tags and path; direction flips; a movie
  with no value sorts last either way; the fast scroll bubble follows the key. TalkBack: [ ].
- [ ] **Quick filters and facets.** Monitored, Downloaded, Released, Wanted, Missing; facets of genre,
  studio, certification, original language, movie status and collection; each can be removed from the
  chips and is kept after leaving. TalkBack: [ ]. 200%: [ ].
- [ ] **Movies below the cutoff (#805).** With a monitored movie on disk that Radarr says is below its quality
  cutoff: its tile in the grid, list and overview and its movie page keep the green Downloaded and add an
  orange line with an upgrade icon and the words "Below cutoff"; the **Below cutoff** quick filter shows
  only such movies, and the colour key counts them. A movie with no file, one that is not monitored and one
  at its cutoff show no line. In Wanted, **Cutoff unmet**, a row reads "Quality SDTV, cutoff Bluray-1080p"
  on 7.0.3 and "Cutoff Bluray-1080p" on 5.6.0.8846. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the tile says
  "Below cutoff"). 200%: [ ].
- [ ] **What is next on a movie tile (#811).** In Movies, sorted by title, an Unreleased movie says its
  next release still ahead ("Digital Mon 28 Dec", "In cinemas Tue 29 Dec" or "Physical ...": the earliest of
  the three that is not past) in the grid, list and overview, with its grey icon; one with no date says
  "Date not announced" and one whose dates are all past says nothing; a Downloaded or Missing movie says nothing extra. Sort by Digital release and the
  sort fact keeps its own line. In **Display options** the switch **Show what is next** is on, and
  turning it off removes the line. Artwork off shows placeholders. Themes: [ ], [ ], [ ]. TalkBack: [ ]
  (the tile reads the whole date). 200%: [ ] (the line wraps). 300%: [ ].
- [ ] **Last searched on the movie page (#809).** Open a monitored Missing movie, on Radarr 7.0.3 and on
  5.6.0.8846: before any search the 7.0 page says "Never searched" (grey, search-off icon) and the 5.6
  page says nothing; press **Search**, wait for the command to end and see the line become "Last
  searched less than a minute ago" on 7.0 (and on 5.6 only if the server sends the time); tap the line
  for the exact time; turn the server off and pull to refresh: the line adds "as last read" and the age
  of the data. A downloaded movie at its cutoff, an unmonitored one and an unreleased one show no line;
  one below its cutoff shows it. Themes: [ ], [ ], [ ]. TalkBack: [ ] (reads the line and the exact
  time). 200%: [ ].
- [ ] **Live progress and Search.** A movie in the queue shows a bar that moves; a Missing movie offers
  **Search** (a Downloading, Unreleased, Unmonitored or Downloaded movie does not) and asks first; one
  search is sent. Themes: [ ], [ ], [ ].
- [ ] **Selection.** Select several movies: edit monitoring, quality profile and tags; the result is on
  the server. There is no root folder or path control.
- [ ] **Selection actions.** Select two movies. **Monitoring** offers Monitored and Not monitored in
  movie words and confirms first. **Rename files** confirms, says the server renames on disk and cannot
  be undone from the app, and sends one request. **Delete** shows the count, the files and the size, has
  Delete files and the exclusion off, needs the acknowledgement, and with Delete files on the files are
  gone from the server. Nothing is sent twice; after an unknown answer the library is read again.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Movie page

- [ ] **Header and facts.** The status chip (To be announced, Announced, In cinemas, Released) with
  icon and word and its meaning on tap; original language, collection, minimum availability, tags and
  alternate titles where the server sends them; links to TMDb, IMDb, Trakt and the trailer; a red Missing
  line for a missing movie. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Previous and next movie.** Open the Library once, then a movie in the middle, the first and the
  last. Expect **Previous movie** and **Next movie** under the action buttons, in sort title order, left
  out at the ends, each opening the neighbour with Back returning to where you came from; a phone that
  never opened the library shows none. Themes: [ ], [ ], [ ]. TalkBack names the movie: [ ]. 200%: [ ].
- [ ] **Delete.** The dialog names the movie, its folder, the file count and the size; files and import
  exclusion are off until chosen; cancelling sends nothing; the movie leaves the library.
- [ ] **Cast and crew photos.** Open a movie with a cast. Expect each cast and crew row to show a round
  40 dp photo beside the name and the character or job, a person icon where Radarr has no picture, and
  no new request beyond the credits. Turn third-party artwork off: person icons and no picture request.
  Scroll the cast and tap **Show all cast**: photos appear as the rows come into view. Themes: [ ], [ ],
  [ ]. TalkBack reads each row as name and character or job, with no mention of the photo: [ ]. 200%: [ ].
  300%: [ ].

### Activity, Wanted, calendar

- [ ] **Wanted.** Missing and Cutoff unmet; the sort keys (on 5.6 Added is offered and last searched is
  not; on 7.0.3 last searched is offered and Added is not); the monitored filter; **Monitor selected**;
  search one, several, all with the count. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **History and blocklist filters.** Filter by event kind (Grabbed, Imported, Download failed, File
  deleted, File renamed, Download ignored), quality and language; the blocklist by protocol; the detail
  sheet of a history row names the movie and only fields the server sent. Expect paging to stay honest.
  There is no date range. TalkBack: [ ]. 200%: [ ].
- [ ] **History and blocklist posters (#767).** Activity, History: each movie event shows the movie's
  poster beside the event word and its icon in the state colour (Download failed in the error colour);
  a movie the server sent no picture for keeps its event icon. More, Blocklist: each row shows its movie's poster (a placeholder when the server sent none); **Select**
  keeps the poster beside the checkbox and every checkbox stays 48 dp. Switch third-party artwork off:
  placeholders only, and the server log shows no picture request. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the
  poster is not read). 200%: [ ].
- [ ] **Needs attention.** A download Radarr will not import (import blocked, failed, stalled client)
  reads Needs attention on the tile, the dashboard and the Activity badge, never Downloading.
- [ ] **Movie queue.** With a Radarr download in the queue, the queue row, the Downloading block on the
  dashboard and Home show the movie's poster and title with the release name beneath; the entry's details
  say Movie and show the indexer, languages and custom format score; an entry whose movie Radarr no longer
  has keeps the release name and no poster. Tapping a download-problem notification opens that entry. Themes: [ ],
  [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Wanted dates and calendar posters.** A movie row on Wanted shows its release date; a movie on the
  calendar shows its poster (a placeholder when third-party artwork is off). Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Week guide posters.** Each row of the week guide starts with the poster of its show, movie, artist or
  book, above the title (initials when there is none or third-party artwork is off); the daily-show row still
  expands from its 48 dp header. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Calendar options.** **Show unmonitored** and a tag filter change the grid at once and are kept;
  a movie with three dates is on three days. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Statistics, status, commands

- [ ] **Statistics.** Totals, movies by state and by release status, profile, decade, genre, studio, tag
  and file quality, **Show as table** on each chart. Expect the numbers to agree with Radarr's own
  library page. Themes: [ ], [ ], [ ]. TalkBack reads the table row by row: [ ]. 200%: [ ].
- [ ] **Status, scheduled tasks, updates, events.** The five blocks of Status read on their own; **More
  about this server** opens Scheduled tasks, Updates and Events; a failing block says so and offers
  **Retry**; no control changes the server. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Server commands.** **Update all**, **RSS sync** and **Search all missing**, each asking first;
  the message started, already running, failed or outcome unknown; the button off while the command is
  queued or running; the same command not sent twice. The same three are offered by the sync button
  of the movie library and of the calendar. Use a small library. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].

### Import existing

- [ ] **Import existing movies.** Open it from the Radarr
  page: the unmapped folders of the root folder are listed, each matched by name; choose, change a match,
  add. Expect each movie to be added where its folder is, nothing to be moved, no field to type a path.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

- [ ] **Import lists.** Open **Import lists** among the shortcuts. Expect one read-only row for each list
  Radarr has: name, kind, Adds automatically, Does not add automatically or Disabled (word, icon and
  colour), monitoring, quality profile and root folder; no address, token or setting is shown and nothing
  can be changed. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Rename

- [ ] **Rename files.** On a movie whose file name differs from the server's naming settings, open
  **More**, then **Rename files**. Expect the current and the new name of each file, a confirmation, the
  files renamed on the server, and the preview read again before anything is sent. A movie with nothing
  to rename says so. Nothing is moved to another folder. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Movie file card

- [ ] **Movie file card.** Open a movie that has a file. Expect its quality, a cutoff line (Cutoff met or
  Below cutoff, each with an icon and a word), size, languages, video and audio, release group, scene name,
  custom formats with their score and the date added; **File history** opens the history of the movie.
  **Change quality, language or release group** opens a form, then a confirmation that names the file and
  says nothing on disk is touched, moved or renamed; after it the card shows the new values. There is no
  field for a path. **Delete file** asks first. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Discover

- [ ] **Discover movies.** With a Seerr linked to the profile, open Discover from the Radarr page.
  Expect shelves of trending, upcoming and recommended movies, a card with Request and Add, and a movie
  already in the library marked as such. A profile without a Seerr offers no Discover. Themes: [ ], [ ],
  [ ]. TalkBack: [ ]. 200%: [ ].

### Search and add

- [ ] **Facts on a movie result.** Search for a movie by name. Each result shows its year and studio, its
  runtime, certification and genres, a release status chip (To be announced, Announced, In cinemas or
  Released: icon, word and colour) and one rating with the site that gave it (IMDb, else TMDb, else the
  first the server sent); a result already in the library says where. A field the server did not send
  is left out, not shown as zero. Themes: [ ], [ ], [ ]. TalkBack reads the title, then the facts, then
  the library: [ ]. 200%: [ ].

### Collections and extra files

- [ ] **Collections.** Add two or more movies of one collection (for example two of a film series) and
  open **Collections** among the shortcuts of the Radarr page. Expect a card for the collection with its
  poster (or a placeholder when third-party artwork is off), "2 of 5 movies in the library", a "3 missing"
  chip (icon, word and colour), Monitored or Not monitored with an icon, and the list of its movies, each
  with In the library or Not in the library. Themes: [ ], [ ], [ ]. TalkBack reads each card as one block:
  [ ]. 200%: [ ].
- [ ] **Open a movie of a collection.** In the list of a collection, tap a movie that is In the library.
  Expect its movie page. A movie that is Not in the library or On the exclusion list has no chevron and
  does nothing. Delete that movie in Radarr, reopen **Collections** without refreshing and tap it: expect
  "This movie is not in the library any more." and the screen unchanged. Themes: [ ], [ ], [ ]. TalkBack
  reads it as a button with "Opens the movie page": [ ]. 200%: [ ].
- [ ] **The collection on a movie page.** Open the page of a movie that belongs to a collection with at
  least one movie you lack. Expect a **Collection** section with the collection name and a strip of
  posters: each with title, year and a state chip with icon and word (**Downloaded** green,
  **Downloading** purple, **Missing** red, **Unreleased**, **On the exclusion list**), the movie of the
  page marked **This movie**, and **Open collection**. Tap a movie you have: its page opens. A movie you
  lack says **Not in your library** and does nothing. In a collection of more than 40 movies the movie
  of the page is in the strip even when it is listed after the 40th. A library last refreshed more than a
  day ago shows **In your library** on its movies, with a line saying so. Stop the server and refresh: the strip stays with
  its age, the reason and **Retry**; the rest of the page stays. Turn third-party artwork off: placeholders
  and no picture request. Themes: [ ], [ ], [ ]. TalkBack reads each poster as one stop with title, year,
  state and whether it opens: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Monitor a collection.** Turn the switch on and off. Expect one change in Radarr each time and the
  card to show what Radarr now holds; refused or lost answers say so and the switch shows the server's
  state after a re-read. Nothing is added by monitoring alone. Themes: [ ], [ ], [ ]. TalkBack: [ ].
  200%: [ ].
- [ ] **Add the missing movies.** On a monitored collection, **Add N missing movies** asks first, names the
  count and the collection, and says whether Radarr will search. Confirm: Radarr adds them to its
  library with the collection's profile and root folder; the app says how many arrived after reading
  again. A second tap while it runs sends nothing. On a collection that is not monitored the button is
  absent and a line says to monitor it. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Extra files.** On a movie with subtitle files beside its video (Radarr's setting to import extra
  files on), the movie page lists them under **Extra files** with the file name, its kind from the
  extension and the language when Radarr names one; a movie with none shows no heading; a refused read says
  so with **Retry extra files**. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

## Lidarr against real servers

Three rounds are recorded here: round 1 (2026-12-07, adapters), [round 2](#round-2-the-lidarr-work-merged-since-round-1-and-a-first-look-at-the-screens) (2026-12-08, adapters and a first look at the screens on an emulator) and [round 3](#round-3-the-whole-lidarr-module-on-main-against-both-versions) (2026-12-10, adapters, the whole module on `main` at bfd5df28). The newest is the one that describes `main`; the earlier ones are kept as they were written.

Verdict of round 1: **no crash found, and one write that ends in the wrong state**. Adding an album of an
artist that is not in the library leaves the album and the artist unmonitored once Lidarr has refreshed
the new artist ([#425](https://github.com/arr-client/arr-client/issues/425)). Three smaller findings:
the combined artist and album search fails as a whole when only Lidarr's album lookup fails
([#426](https://github.com/arr-client/arr-client/issues/426)); changing an artist's metadata profile in the
edit sheet makes Lidarr remove albums and the sheet does not say so
([#427](https://github.com/arr-client/arr-client/issues/427)); and two history events read "Other event"
([#428](https://github.com/arr-client/arr-client/issues/428)). The audit's
[#411](https://github.com/arr-client/arr-client/issues/411) (a stalled download reads Downloading) was
confirmed on 2.0.7.3849 and commented on. Lidarr is **partly verified**: this round ran the adapters, not
a screen and not a device, and the "Not run" list below is long.

Date: 2026-12-07, about 14:15 to 15:00 UTC (the container clock). **How it was run**: no emulator and no
APK. The app's own code ran in throwaway Dart tests (not committed): the app's real HTTP client
(`InstanceHttpClient`, the `X-Api-Key` header) behind the module's allow-list client, into the real
`LidarrModule.probe`, `LidarrLibraryAdapter` (reads, edit, `bulkEdit`, delete, `deleteFile`),
`LidarrLookupAdapter`, `LidarrCommandAdapter`, `LidarrReleaseAdapter`, `LidarrQueueAdapter` (manual import
included), `LidarrHistoryAdapter`, `LidarrCalendarAdapter` and `LidarrWantedAdapter`, and the shared health
read. No request left the module's allow-list. Every result below was read back from the server by a
separate plain request (not from the adapter's own answer) unless it says otherwise. Code under test: main
at **b1d053f7** (the commits after it are documents only).

Servers, all throwaway containers:

- **2.0** is Lidarr **2.0.7.3849** (`lscr.io/linuxserver/lidarr:2.0.7.3849-ls153`, built 2023-12-10), the
  newest 2.0.x; the minimum the app enforces is 2.0 and **2.0.0 itself was not run**.
- **3.1** is Lidarr **3.1.6.5079** (`3.1.6.5079-ls50`, the tag of the dev stack and of the recorded
  fixtures), the version the app was tested with. No newer build was tried (the newest tags were develop
  and nightly 3.2.x): **not run**.
- One qBittorrent **4.4.5** (`4.4.5-r3-ls230`) for both (each Lidarr with its own category), and nginx
  1.31.10 as a fake Torznab indexer and as the host of made-up `.torrent` files. Lidarr's own metadata
  service on the internet answered the lookups, so artists and albums are real MusicBrainz ones (Portishead,
  Boards of Canada, Kraftwerk, Aphex Twin, Daft Punk, Burial, Tricky, Massive Attack, Orbital).
- Files were generated: tiny MP3s with ID3 tags (artist, album, title, track number) and silent frames,
  which Lidarr read as MP3-128. Four tracks of Portishead's Dummy were put under the artist folder and
  imported by the app's own "Rescan files" command. The indexer returns the same six made-up releases for
  every query; Lidarr's RSS sync grabbed two of them by itself (stalled torrents with no source). One
  more release came from `release/push` with a made-up torrent whose payload (one MP3 of Dummy) already
  sat in the downloads folder: qBittorrent had it complete, and Lidarr held it as import failed ("Has
  missing tracks"), the case for the manual import.

Containers, volumes, the network, the qBittorrent image and the 2.0.7 image were removed afterwards, and
so were the scratch files.

### Results

Every action below was read back from the server unless it says otherwise. "Both" is 2.0.7.3849 and
3.1.6.5079.

| Area | Check | Versions | Result |
|---|---|---|---|
| Connect | `probe`: the version it reports equals `system/status`; no newer-version note | Both | Pass: 2.0.7.3849 and 3.1.6.5079 accepted (minimum 2.0, tested 3.1.6.5079) |
| Connect | A wrong API key; a closed port; the address of qBittorrent (read from the host, it answers 401 to the app) | Both | Pass for the first two: `AuthFailed`, `Unreachable`. The qBittorrent address reads as `AuthFailed` ("API key rejected"), not "Not a Lidarr server"; a non-Lidarr JSON answer was not run |
| Search | Artist and album lookup of "portishead": 3 artists and 10 albums, titles, MusicBrainz ids and order equal to `artist/lookup` and `album/lookup`; `lidarr:<id>` finds the artist | Both | Pass |
| Search | The add options: quality profiles, metadata profiles, root folders and tags are the server's; the seven monitor options | Both | Pass |
| Add | Add an artist with the second root folder, quality profile 3, metadata profile, a tag and monitor "First": the path is under the second folder, profile and tag read back, only the oldest album monitored | Both | Pass |
| Add | Add with monitor "Latest" (only the newest album), "All" (2 of 2), "Future" (0 of 14), "Missing" (5 of 5), "Existing" (0 of 10; no files) | Both | Pass |
| Add | Add with "Search for missing albums" on (Burial): `MissingAlbumSearch` ran | 3.1 and 2.0 | Pass |
| Add | The same artist added a second time | Both | Pass: `Conflict` (the 400 with `ArtistExistsValidator`) |
| Add | Add an album of an artist that is not in the library (Kraftwerk, "Autobahn", monitor none): the album and the artist were created | Both | **Finding** [#425](https://github.com/arr-client/arr-client/issues/425): monitored at the 201, unmonitored with every other album after the refresh of the new artist |
| Library | The artist list (5 artists on 3.1, 4 on 2.0): title, monitored, quality profile, path, size on disk and tags of each equal the raw record; the state words (Partly downloaded, Missing, Unmonitored, Downloaded) | Both | Pass |
| Library | One artist; its albums (title, monitored, release date, type, size on disk); an album's tracks (number, disc, duration, has-file) and the track files (id, path, size, quality MP3-128); the cached list; credits (none offered) | Both | Pass |
| Library | An unmonitored album with 4 of 11 tracks on disk reads Downloaded; Lidarr's own `trackCount` for it is 4 | Both | Seen. It follows Lidarr's counts |
| Commands | "Rescan files": accepted, completed, `commandStatus` equals the server; the 4 stand-in MP3s became track files (MP3-128) | Both | Pass |
| Commands | Search automatically for an album and for an artist, refresh album, refresh artist: started, completed, status equals the server | Both | Pass |
| Monitor | The album switch off and on: only that album changed; the artist switch off and on: the rest of the record unchanged | Both | Pass |
| Monitor | The seven monitor options applied to an artist with 3 albums (`albumstudio`): All, None, First, Latest, Existing (the album with files), Missing (the two without), Future | Both | Pass. Future was checked against an empty set only: no album of the data had a release date to come |
| Edit | Quality profile and tag changed: only those two fields differ afterwards; changed back: the record equals the one read before; the monitored switch alone | Both | Pass. Lidarr also queued a `MoveArtist` with the same source and destination and `moveFiles` false after each edit: nothing was moved |
| Edit | The metadata profile changed to "None" | 3.1 through the adapter, 2.0 by the same request made by hand | **Finding** [#427](https://github.com/arr-client/arr-client/issues/427): the two albums without files were gone one second after the 202; back to "Standard" they stayed gone until a refresh of the artist |
| Bulk | `PUT artist/editor` for two artists: monitored, quality profile, add a tag; then remove the tag; then monitored off | Both | Pass: only those fields moved; a third artist was untouched |
| Search | Interactive search of an album and of an artist: 6 releases from the one fake indexer; guid, indexer, title, size, quality, seeders, leechers, download-allowed and every rejection equal `GET release`. The rejections were "Wrong album", "Album wasn't requested", "Release in queue already meets cutoff: MP3-128 v1" and "FLAC is not wanted in profile" | Both | Pass |
| Search | Grab of "Portishead - Dummy (1994) MP3 320": the queue holds it, a `grabbed` event names the album, qBittorrent has the torrent in the instance's category | Both | Pass |
| Queue | The queue (2 entries each time): title, download id, album, artist, quality, size, size left, client, protocol equal the raw entry. A stalled entry (status warning, tracked downloading, "The download is stalled with no connections") reads status warning, severity ok, no manual import. A completed entry Lidarr could not import (`importFailed`, "Has missing tracks", "Worst track match: 50.0 % vs 60 %") reads import blocked and needs a manual import | Both | Pass. The stalled entry makes its artist and album read Downloading: confirmed [#411](https://github.com/arr-client/arr-client/issues/411) |
| Queue | Remove one entry from the client and block it; remove one with the client's copy kept and no block | Both | Pass: the first left the blocklist with the release and qBittorrent without the torrent; the second left the torrent and added nothing to the blocklist |
| History | The first page, the history of an album, of an artist (`history/artist`) and `history/since`: counts, titles, album and download id equal the raw events | Both | Pass. `albumImportIncomplete` and `downloadImported` read "Other event": [#428](https://github.com/arr-client/arr-client/issues/428) |
| History | "Mark as failed" on a `grabbed` event: a `downloadFailed` event and a blocklist entry ("Manually marked as failed", torrent, indexer name) | Both | Pass |
| Blocklist | The blocklist read equals the raw list; removing the entry | Both | Pass |
| Manual import | The candidates of the import-failed entry equal `manualimport?downloadId=`: path, size, matched artist, album, release, track id, quality MP3-128, the two rejections; the 38 qualities equal the server's definitions; the import release of the album (Dummy, CD, 11 tracks); reprocess | Both | Pass. On 3.1, after reprocess the rejection read "Album match is not close enough: 67.5 % vs 80 %" and the app still offered the import |
| Manual import | The import of that file (`ManualImport` command): "Manually imported 1 files", a fifth track file, `trackFileImported` and `downloadImported` in the history, the queue entry gone after the next refresh of Lidarr | Both | Pass. The file kept the download's name and sits in the artist folder (no rename setting) |
| Wanted | Missing (4 albums) and Cutoff unmet (the album whose files are MP3-128 under the "Lossless" profile): the same albums in the same order as the server for the app's one order, release date descending | Both | Pass. The app offers no sort and no total (it keeps no `totalRecords`); the server also sorted by `albums.title`, `artists.sortName` and `albums.added` on 3.1 |
| Calendar | The calendar window of April 2008 (Third) with unmonitored shown, and of August 1994 (Dummy) without: equal to `calendar` | Both | Pass. The window "next 30 days" held no album, so Home's "Coming up" was not exercised |
| Health | Health and disk space: sources, messages, paths, total space equal the raw reads | Both | Pass. 3.1 had no issue; 2.0 had "New update is available". The free bytes changed between two reads, the paths did not |
| Delete | The file of a track: gone from the server and from disk, the other four stayed, the album stayed with one file fewer; the same file again | Both | Pass; `NotFound` for the second |
| Delete | An album with the files kept and the exclusion on: the album is gone, the others stay, an exclusion "Kraftwerk - Kraftwerk 2" exists | Both | Pass |
| Delete | An artist: neither option; exclusion only; files and exclusion; files only (the folder was gone from disk, no exclusion); an artist already gone; reading a deleted artist | Both | Pass: each read back, `NotFound` for the last two |

Not a finding, but seen: the Lidarr queue kept the manually imported entry for a short while (it was gone
at the next read about a minute later); the metadata service of Lidarr answered 503 for the album lookup
of two of the nine terms tried, so a search can fail for reasons outside the app
([#426](https://github.com/arr-client/arr-client/issues/426)).

Defects of this round, ranked (data loss, wrong data, crash, missing feature, cosmetic):

1. **Data loss risk (server behaviour, the app does not warn)**,
   [#427](https://github.com/arr-client/arr-client/issues/427): the metadata profile in the edit sheet.
2. **Wrong data**, [#425](https://github.com/arr-client/arr-client/issues/425): an album added with a new
   artist ends unmonitored.
3. **Missing feature**, [#426](https://github.com/arr-client/arr-client/issues/426): partial search
   results when the album lookup fails.
4. **Cosmetic**, [#428](https://github.com/arr-client/arr-client/issues/428): history events read "Other
   event".
5. Existing, confirmed: [#411](https://github.com/arr-client/arr-client/issues/411) (the stalled entry
   reads Downloading; the other half, an announced album reading Missing, was not run).

Where the real servers answered as the adapter expects, which the audit doubted
([#414](https://github.com/arr-client/arr-client/issues/414)) for 2.0: `trackfile` with `albumId` and
`artistId`, `albumstudio`, `album/monitor`, `queue` with `includeUnknownArtistItems`, `history/artist`,
`manualimport`, `release` and `artist/editor` all behaved as on 3.1.6.5079, so the minimum in
`lidarr_module.dart` stays 2.0 for what ran. The only difference seen between the two versions is the
health message ("New update is available" was read on 2.0.7.3849 only).

### Not run in round 1

- **Every screen, the release build and any device**: this round ran adapters, not widgets. Nothing was
  looked at, and nothing at 200% text, in the dark theme or with TalkBack. The audit's round on an emulator
  (connect and failure classes on screen, library, artist and album screens, edit, delete, add, queue,
  history, blocklist, manual import, wanted, calendar, Home, notifications) is **not done**.
- **Contract fixtures of 2.0.7.3849**: recorded afterwards, see
  [Lidarr 2.0.7.3849 contract fixtures](#lidarr-2073849-contract-fixtures). 2.0.0 to 2.0.6 and the 2.x
  line between 2.0.7 and 3.1.6 have none.
- **Versions**: 2.0.0 to 2.0.6, the 2.x line between 2.0.7 and 3.1.6 (for example 2.14), Lidarr 3.2
  develop and nightly, and a Lidarr below 2.0 (the version refusal).
- **Connect and failures**: HTTPS, a self-signed or changed certificate, a proxy, basic authentication, a
  slow or cut answer, a restart, a changed key, a locked database, a server that answers with a web page;
  a Lidarr answering `appName` of another service ("Not a Lidarr server").
- **Add**: an album of an artist that is already in the library, an album with search now on, several tags,
  an add that lost a race, an artist on the exclusion list.
- **Unreleased albums**: an album with a release date to come (the state Unreleased, the calendar's coming
  up, Home), and the first half of [#411](https://github.com/arr-client/arr-client/issues/411).
- **Manual import**: files that replace a track's existing file (Lidarr deletes the old file), a mix of
  releases, a mismatched album, a download folder with many files, "Rename" and recycle bin settings.
- **Queue and download**: a download that transfers (the torrents had no source), a failed entry, a
  download client that is down, "grab now" of a delayed entry, the search for a replacement.
- **History and lists**: more than one page, the other event kinds, and Wanted past one page.
- **Files**: real audio (media information, bit depth, sample rate, the cutoff flag of a file; the adapter
  does not read the flag), and the quality of anything but MP3-128.
- **Home, notifications and the background checks**: the notification engine and Home were not run; only
  the adapters that feed them (`history/since`, health, queue) were.
- **Selection and bulk**: the library's selection sheet (the adapter's `artist/editor` was run directly),
  and that Lidarr has no bulk monitoring, rename or delete.
- **Scale and platform**: libraries of 500 and 1500 artists, other time zones, TalkBack, a physical phone,
  other Android versions, the arm64 APK.
- **Real services**: a real indexer, and a real download of music.

What only a person or a device can check (a physical phone, TalkBack, real indexers, the release-key update
path) is, as for Sonarr and Radarr, not claimed by anything in this section
([the list](#sonarr-what-is-left-for-the-owner)).

### Round 2: the Lidarr work merged since round 1, and a first look at the screens

Verdict of round 2: **no crash seen, and seven defects found and filed**, none of which loses data:
[#448](https://github.com/arr-client/arr-client/issues/448) to
[#454](https://github.com/arr-client/arr-client/issues/454) (list below). The new requests read and wrote
as designed on Lidarr 2.0.7.3849 and 3.1.6.5079 in the cases run. This round also opened a release build
on an emulator, on most screens against 3.1.6.5079 and on a few against 2.0.7.3849. Lidarr stays **partly
verified**: no phone, no TalkBack, no 200% text, no dark theme, and the "Not run" list below applies.

Date: 2026-12-08, from about 02:29 UTC (the container clock). **How it was run**, in two parts:

- **Adapters**, as in round 1: throwaway Dart tests (not committed) with the app's real HTTP client behind
  the module's closed allow-list, into the module's real adapters. Results were read back by separate plain
  requests unless the row says otherwise. Code under test: main at **d22b8dd6**, and for the two import
  rows main at **60ad201c** ([#445](https://github.com/arr-client/arr-client/pull/445), merged while the
  round ran).
- **Emulator**: a release APK (x86_64) of **d22b8dd6**, signed with a throwaway key, on a headless Android
  36 emulator (`google_apis`, Pixel 6 profile), light theme, default text size, no TalkBack. Lidarr was
  added through the app's own screens. The screens were driven by script and looked at; what they showed
  was not compared with the server field by field.

Servers, all throwaway containers, removed afterwards: Lidarr **3.1.6.5079**
(`lscr.io/linuxserver/lidarr:3.1.6.5079-ls50`) and **2.0.7.3849** (`2.0.7.3849-ls153`), one qBittorrent
4.4.5 (`4.4.5-r3-ls230`) and nginx 1.31.10 as a fake Torznab indexer. Metadata came from Lidarr's real
service. Files were generated MP3 stand-ins. One album's release date (Burial, "Untrue") was moved ten
days ahead by editing the server's database, as a stand-in for an announced album.

#### Results of round 2: adapters

"Both" is 2.0.7.3849 and 3.1.6.5079.

| Area | Check | Versions | Result |
|---|---|---|---|
| Add | Add artists with monitor new albums all, new and none; the value reads back | Both | Pass |
| Add | Search result facts (artist type, disambiguation, genres, status, rating; album type, track count, genres, rating) equal the server's record | Both | Pass |
| Add | [#425](https://github.com/arr-client/arr-client/issues/425) again: an album added with a new artist, monitor "None", is still monitored after the refresh | Both | Pass for the album. The artist ends unmonitored, so the album is not in Wanted: [#450](https://github.com/arr-client/arr-client/issues/450) |
| Library | Tiles equal the raw records (tracks, files, albums, size, status, type, monitor new albums, metadata profile, path, links, rating); the thirteen sort keys both ways (the order of monitored status was only observed) | Both | Pass. An artist with 0 of 0 tracks sorts as 100% by track progress, as Lidarr counts it |
| Library | Quick filters (All, Monitored, Unmonitored, Missing, Continuing, Ended); filters on artist type, genre, metadata profile, quality profile and tag | Both | Pass |
| Library | Music statistics equal the sums of the server's artist list | Both | Pass |
| Library | An artist with only an announced album wanted | Both | 3.1: Unreleased. 2.0.7: the artist page and album read right, the artist tile reads Missing: [#452](https://github.com/arr-client/arr-client/issues/452) |
| Artist page | Albums equal the raw list, with types and secondary types (Live, Compilation, EP, Single; 32 Joy Division albums); an album with a date to come reads Unreleased | Both | Pass |
| Writes | Monitor new albums edited to none, new and all; the album row's switch off and on; the row's search (`AlbumSearch` completed) | Both | Pass: only the field or album chosen changed (3.1 also shows the new value in the artist copy inside `lastAlbum`) |
| Queue | Entries name the artist and album; a stalled and an import-failed entry read Needs attention, on the artist too ([#411](https://github.com/arr-client/arr-client/issues/411)) | Both | Pass. Covers are missing on 2.0.7: [#448](https://github.com/arr-client/arr-client/issues/448) |
| Queue | Interactive grab and Mark as failed; remove with block | Both; remove 3.1 only | Pass. On 2.0.7 the grabbed entry was not in the queue at that moment, so the removal was not run there |
| History | The event filters against the server for the same query, a quality filter, and the blocklist's protocol filter; `downloadImported` and `albumImportIncomplete` are named ([#428](https://github.com/arr-client/arr-client/issues/428)) | Both | Pass. Grabbed, Download failed, Imported, File renamed and File deleted had events; File retagged and Download ignored were compared as empty lists only |
| Wanted | Missing and Cutoff unmet, sorted by release date, title, artist and last searched, both directions, monitored and unmonitored: 32 lists per version equal the server's; Monitor selected off and on; the missing count | Both | Pass. 2.0.7 sends no search time, so every row reads "Never searched": [#449](https://github.com/arr-client/arr-client/issues/449) |
| Commands | Update all, RSS sync and Search all missing complete and show as running; a search for a selected artist | Both | Pass |
| Import | One file imported by hand (`ManualImport`); Recently added and Downloaded today show it | Both | Pass; no cover on 2.0.7 (#448) |
| Calendar | The next 30 days hold the announced album, Unreleased, with its cover | 2.0.7 | Pass. Not run on 3.1: a refresh had restored the real date |
| System | Status, health, disk space, root folders, running commands, scheduled tasks, updates, events by level with paging | Both | Pass. 2.0.7's update list marks none as installed |
| Bulk | The seven monitoring options on two artists (a third untouched); monitored off and on; Rename files (renaming on in the server; the names changed on disk); delete a track file | Both | Pass |
| Bulk | Delete two artists with neither option; delete with files and exclusion (folders gone, two exclusions) | Both | Pass. A bulk delete of an artist already gone answers 500, read as a server error |
| Import existing (60ad201c) | The folders offered are those of each root folder that are no artist's path; two artists added each keep the folder the server listed; a second add is a conflict; nothing on disk changed; a made-up folder name finds no artist | Both | Pass. Neither version sends `unmappedFolders`. One name had four artists; the test added the first, the screen's choice between them was not run |
| Import lists (60ad201c) | One Last.fm list made on the server: kind, automatic add, search, monitor, profile names and root folder | Both | Pass |

#### Results of round 2: emulator

| Screen | Versions | Seen |
|---|---|---|
| Add service | Both | "Connected to Lidarr 3.1.6.5079" and "Connected to Lidarr 2.0.7.3849" |
| Home, Lidarr page, Statistics, Status, Scheduled tasks, Updates, Events | 3.1 | Open and filled. Status says "No unmapped folders" although Lidarr reports none either way ([#453](https://github.com/arr-client/arr-client/issues/453)) and shows the package link as raw text ([#454](https://github.com/arr-client/arr-client/issues/454)) |
| Music library | Both | States, progress and quick filters. 3.1 shows posters; 2.0.7 sent no artist images, so placeholders |
| Artist page and album page | 3.1 | Open and filled. The link buttons push the albums about two screens down: [#451](https://github.com/arr-client/arr-client/issues/451) |
| Edit artist | 3.1 | Choosing another metadata profile and saving asks "Change the metadata profile?" ([#427](https://github.com/arr-client/arr-client/issues/427)); the change was then discarded |
| Selection and bulk delete | 3.1 | Edit, Monitoring, Rename files and Delete offered; Delete needs the tick. Two deletes of two artists each left the library and did not come back on a refresh; the artists could be added again afterwards |
| Queue, History, Blocklist | 3.1; queue on both | Named entries, event chips, a stalled entry with the Activity badge; no cover in the 2.0.7 queue (#448) |
| Wanted | Both | 3.1 shows a search time where there is one; 2.0.7 still reads "Never searched" after a search from the row (#449) |
| Calendar | 3.1 | Agenda opens; nothing in the next 30 days |
| Search and add | 3.1 | Artists and Albums results with facts; an artist added with the form; then "Already added" |
| Server commands | 3.1 | RSS sync asked first and ended "Done" |
| Interactive search and grab | 2.0.7 | Six releases; "Grab accepted", then the entry in the queue |

Seen and not filed: after a bulk delete, `GET artist` kept listing the deleted artists for 15 to more than
45 seconds on both versions (once for minutes on 2.0.7, until a restart), while `GET artist/{id}` answered
404. The app hides what it deleted until its next read; on the emulator no refresh showed them again. A
single delete updates the list at once. 2.0.7 also sent no `lastAlbum` or `nextAlbum` for most artists.

Defects of this round, ranked:

1. **Wrong data**: [#450](https://github.com/arr-client/arr-client/issues/450) (both versions),
   [#452](https://github.com/arr-client/arr-client/issues/452) and
   [#449](https://github.com/arr-client/arr-client/issues/449) (2.0.7).
2. **Missing artwork**: [#448](https://github.com/arr-client/arr-client/issues/448) (2.0.7).
3. **Usability and cosmetic**: [#451](https://github.com/arr-client/arr-client/issues/451),
   [#453](https://github.com/arr-client/arr-client/issues/453),
   [#454](https://github.com/arr-client/arr-client/issues/454).

#### Not run in round 2

- **A physical phone, TalkBack, 200% text, the dark and true black themes**, the arm64 and armeabi-v7a
  builds, and the release key.
- **Screens not opened**: Import existing artists and Import lists (not in the build that was installed);
  manual import; queue removal and Mark as failed; saving an edit; the monitored switches and album search
  buttons; the single delete of an artist, album or track file; the sort, filter and display sheets; the
  statistics drill-down; notifications and background checks; any screen of 2.0.7 beyond those in the table.
- **A failing album lookup** ([#426](https://github.com/arr-client/arr-client/issues/426)): the metadata
  service did not fail, so the fix was not exercised against a server.
- File retagged and Download ignored events with data; an announced album on 3.1's calendar; a real
  announced album (the date was edited).
- A download that transfers, a download client that is down, HTTPS, a proxy, libraries of any size, other
  versions, a real indexer and real audio.

### After round 2: merged without an emulator run

These were merged after the build that round 2 opened (d22b8dd6). **None was run on the emulator or on a
phone.** All have automated tests. What each pull request records as tried on a throwaway server:

| Change | Tried on a real server | Not tried on one |
|---|---|---|
| Rename and retag preview and run ([#446](https://github.com/arr-client/arr-client/pull/446)) | 3.1.6.5079: the previews and both commands recorded as fixtures, with four generated files; both commands completed | A run of the app itself; 2.0.7.3849 |
| Album facts, file cards, change of quality and of edition ([#456](https://github.com/arr-client/arr-client/pull/456)) | 3.1.6.5079: fixtures, and how Lidarr re-matches files after an edition change | A run of the app itself; any write on 2.0.7.3849 (its recorded reads are tested); release group and scene name |
| 2.0.7 covers, search time, waiting artist ([#458](https://github.com/arr-client/arr-client/pull/458)) | 2.0.7.3849: one new recording of a waiting artist; the other two fixes use the earlier recordings | The three fixed screens |
| Album added with monitor None ([#459](https://github.com/arr-client/arr-client/pull/459), [#450](https://github.com/arr-client/arr-client/issues/450)) | Both versions, by hand: the artist stays monitored and the album is in `wanted/missing` | A run of the app itself |
| Artist links, unmapped folders, package link ([#459](https://github.com/arr-client/arr-client/pull/459)) | Nothing new | All of it |
| **Search for it now** on an album add ([#462](https://github.com/arr-client/arr-client/pull/462)) | Both versions without an indexer: the three cases of an added album with search on, run with the app's own adapter through its allow list | The screen; a failed or lost search request |
| No album add during an artist's first scan ([#469](https://github.com/arr-client/arr-client/pull/469), [#463](https://github.com/arr-client/arr-client/issues/463)) | Both versions: the loss reproduced, then the app's own adapter refused a second album during the scan and found it already there afterwards | The screen. Monitoring an album during that scan is still undone by Lidarr |
| Artist poster with no listed image ([#466](https://github.com/arr-client/arr-client/pull/466)) | 2.0.7.3849: the server's answers at the poster address | The app showing it |
| Wrapping filter chips ([#457](https://github.com/arr-client/arr-client/pull/457)); the same network is not a change ([#465](https://github.com/arr-client/arr-client/pull/465)) | Nothing | A device |

### Round 3: the whole Lidarr module on `main`, against both versions

Verdict of round 3: **no crash, and two defects filed**: a manual import that replaces files can delete them and import nothing while the command reads
`Completed`, on both Lidarr 2.0.7.3849 and 3.1.6.5079 ([#593](https://github.com/arr-client/arr-client/issues/593), P1, because it can lose data), and a monitor option applied to an
artist that was set to None never turns the artist monitored again ([#594](https://github.com/arr-client/arr-client/issues/594), P3). Everything else read and
wrote as designed on Lidarr 2.0.7.3849 and 3.1.6.5079. Lidarr stays **partly verified**: this round ran the app's adapters, not a screen, a phone, an
emulator or a real indexer.

Date: 2026-12-10, from about 22:30 to 23:10 UTC (the container clock). **How it was run**: no emulator and no APK. The app's own code ran in throwaway Dart
tests (not committed): the app's real HTTP client (`InstanceHttpClient`, the `X-Api-Key` header) behind the module's closed allow-list client, into the real
`LidarrModule.probe`, `LidarrLibraryAdapter` (reads, `setMonitored`, `edit`, `applyMonitorOption`, `bulkEdit`, `delete`, `deleteFile`),
`LidarrLookupAdapter` (lookup, add, `importRoots`, `addExisting`, `importLists`), `LidarrCommandAdapter` (including the library commands),
`LidarrReleaseAdapter`, `LidarrQueueAdapter` (manual import included), `LidarrHistoryAdapter` (with its filters), `LidarrCalendarAdapter`,
`LidarrWantedAdapter` (its sorts), `LidarrSystemAdapter`, `LidarrFiles` (rename and retag, preview and run) and `LidarrAlbumEditor` (edition and quality).
No request left the module's allow-list. Results were read back from the server by a separate plain request unless a row says otherwise. Code under test:
main at **bfd5df28**, so every Lidarr pull request merged to that point (#446 to #508 among them) was in the code. The set-up of the servers, and the
recording of fixtures, were plain requests and `podman exec`, not the app.

Servers, all throwaway containers on one network, removed afterwards with their volumes and the network:

- **Lidarr 2.0.7.3849** (`lscr.io/linuxserver/lidarr:2.0.7.3849-ls153`, the newest 2.0.x; the app enforced a minimum of 2.0 during the round and raised it to 2.0.7 afterwards, on 2026-12-11; **2.0.0 to 2.0.6 were not
  run**) and **Lidarr 3.1.6.5079** (`3.1.6.5079-ls50`, the tested version and, on the day, the newest stable release; the prereleases 3.2.x and 4.0.0 were not
  run).
- **qBittorrent 4.4.5** (`4.4.5-r3-ls230`) for 2.0.7 and **qBittorrent 5.3.1** (`5.3.1_v2.1.3-ls490`) for 3.1. Lidarr 2.0.7.3849 **cannot sign in to
  qBittorrent 5.3.1** ("Authentication failure" when saving the download client); 3.1.6.5079 can. That is Lidarr's, not the app's, and it was seen only with these two versions.
- **nginx 1.31.10** as a fake Torznab indexer (one release, "Portishead - Dummy (1994) [MP3 320]") and as the host of one generated `.torrent` file, made of the
  five generated MP3 stand-ins (sine waves at 192 kb/s tagged as Portishead's Dummy). The data was already on the downloads folder, so qBittorrent
  completed each torrent at once; **no transfer over a network happened**.
- Lidarr's real metadata service answered the lookups. It failed some requests during the round ("Invalid response received from LidarrAPI", seen in Lidarr's
  log for an album lookup of "four tet" and "Nils Frahm").
- Two artists were added first (Portishead, with the five files; Burial, with none); the other artists below were added by the round itself. "Rename
  tracks" was **off**, as Lidarr ships it, until the rename rows.

#### Results of round 3

"Both" is 2.0.7.3849 and 3.1.6.5079.

| Area | Check | Versions | Result |
|---|---|---|---|
| Connect | The probe reads the name and version | Both | Pass: `Lidarr`, `2.0.7.3849` and `3.1.6.5079`, neither newer than tested |
| Connect | A wrong key; a closed port; the address of the server's own web page (a path of the UI); the base address `/api/v1` | Both | Pass: `AuthFailed`, `Unreachable`, `ProxyInterception`, `WrongService`. A non-Lidarr JSON answer was not run |
| Library | Every artist equals the server (name, monitored, track files, tracks, albums, size on disk); states read Partly downloaded for 5 of 45 tracks and Missing for 0 of 30 | Both | Pass. 3.1 lists four images for an artist and the poster address carries `lastWrite`; 2.0.7 lists none and the app builds the poster address |
| Library | The albums of each artist equal the raw list (title, type, monitored, track files, tracks); an album's tracks and track files (quality MP3-192, codec, bit rate, sample rate, size); an album's genres, 20 editions, duration; the root folder, 3 quality profiles, 2 metadata profiles; an unknown artist reads NotFound | Both | Pass |
| Lookup | "portishead": 3 artists and 10 albums; `lidarr:<id>` finds the artist held (one existing reference); the add options offer the seven monitor options and the three choices for new albums | Both | Pass. One run on 3.1 returned the 3 artists and **no albums** while Lidarr's album lookup failed in its metadata service: the app showed what it had. The same term gave 10 albums on the next run |
| Add | An artist with each monitor option: All 5 of 5 albums monitored; Future 0 of 14; Missing 6 of 6; Existing 0; First 1 of 19; Latest 1 of 12; None 0 of 12 and **the artist unmonitored**; each with Monitor new albums "all" and the folder under the root | Both | Pass. Adding the same artist again is a `Conflict` |
| Add | An album of a new artist (Kraftwerk, Autobahn): the album and the artist are monitored; a second album of that artist while Lidarr scans it is refused (`NotReady`, [#469](https://github.com/arr-client/arr-client/pull/469)); after the scan only that album is monitored (1 of 10) | Both | Pass |
| Import existing | The folders of the root offered are the two not held by an artist; a folder name finds ten artists; adding Nils Frahm with the folder the server listed keeps `/music/Nils Frahm/` and monitor None; the folder leaves the list | Both | Pass. Import lists: **none existed**, so the read returned an empty list; the mapping of a real list was run in round 2 |
| Monitoring | The artist switch off and on; an album's switch off and on | Both | Pass |
| Monitoring | The seven monitor options on one artist with two albums: None 0 of 2, Existing 0, Missing 2, Latest 1, First 1, Future 0, All 2 | Both | Pass for the albums. **The artist was unmonitored by None and stayed so after every other option** ([#594](https://github.com/arr-client/arr-client/issues/594)) |
| Edit | A quality profile and a tag change only those fields (3.1 also shows `lastAlbum` changing, the artist copy inside it); changing them back leaves the record equal to the one read before; Monitor new albums all, none and new read back | Both | Pass |
| Bulk edit | Quality profile and a tag added to two artists, then removed | Both | Pass |
| Commands | Refresh, rescan, artist search and album search complete; Update all and RSS sync from the library commands complete; the running list is empty afterwards; the missing count is 3. **Search all missing was not run** | Both | Pass |
| Release | Interactive search of an album: one release, MP3-320, no rejection, from the fake indexer | Both | Pass |
| Grab | A grab whose torrent file Lidarr cannot read is answered 500 ("The hash root is missing for file ...") and read as a `ServerError`; with a valid torrent the grab is accepted, the entry is in the queue and `grabbed` is in the history | Both | Pass. What the screen says for the 500 was not run |
| Queue | A completed entry reads importPending, then **import blocked** with "Has missing tracks" (five times), severity warning, needs a manual import; Remove with client and blocklist empties the queue, adds one blocklist entry and the removal also deletes the downloaded files; unblocking empties the blocklist | Both | Pass |
| History | After a grab, a removal and Mark as failed: grabbed, failed and importIncomplete events; the history of an album and of an artist; since a date; the seven kinds as filters (grabbed 1, failed 2 and so on) and 38 qualities to filter by | Both | Pass |
| Manual import | Five candidates, each matched to the artist, album and track, rejection "Has missing tracks", 38 qualities to choose; tracks chosen by hand and reprocessed; the import: 3.1 "Manually imported 5 files", the album's files 5 to 10, `downloadImported` and five `imported` events, the queue entry gone; 2.0.7 the same with the message `Completed` | Both | Pass. In two runs Lidarr's reprocess **answered other tracks than the ones sent** (or none, "Has unmatched tracks") when the album already had files; the app marks that as overruled and cannot import |
| Manual import | Files that replace the files of tracks that already have one, with file names already taken in the artist folder | Both | **Finding** [#593](https://github.com/arr-client/arr-client/issues/593): on 2.0.7 the five old files were deleted, none was imported (`DestinationAlreadyExistsException`), the command read `Completed`, the album went from 10 to 5 files. The builder of the fix reproduced the loss on 3.1.6.5079 too: five files deleted, none imported, and 3.1.6.5079 answered "Manually imported 5 files". The server's own message cannot be trusted. In this release the app warns before sending (how many chosen tracks already have a file, and name collisions) and reports after the command ("deleted N files and imported none") for music and books; it does not prevent the loss, and the after-check compares file ids, so it cannot see a loss if a rescan adds files meanwhile. Readarr's book path is covered by a fake only |
| Wanted | Missing sorted by release date, title and artist (3.1 also by last search), monitored; unmonitored shows 2 albums; Cutoff unmet is empty | Both | Pass. 2.0.7 sends no search time and the app offers three sorts there |
| Calendar | All dates with unmonitored: 5 albums; the coming week: none; recently added: none (before any import) | Both | Pass. An announced album was **not** made this round |
| Rename | Renaming is refused while Lidarr's Rename Tracks is off (`RenamingRefused`); with it on, the preview lists 5 files with the names Lidarr would give; renaming two files changed their names on disk; the preview then lists 3 | Both | Pass |
| Retag | The tag scrub setting reads off; the preview lists the files with their tag changes; retagging two files empties them from the preview | Both | Pass |
| Edition | Choosing another of the 20 editions: the album has **no linked file at once** (5 to 0); choosing the first back: the files were linked again within 2 seconds, 5 of 5 on 3.1 and 3 of 5 on 2.0.7 (the other two had been matched to other tracks by hand earlier) | Both | Pass as documented in the decision of [#416](https://github.com/arr-client/arr-client/pull/456); a read made at once shows no files |
| Quality | A track file's quality set to FLAC reads FLAC, the path and size are unchanged; set back to MP3-192 | Both | Pass |
| Delete | A track file: gone from the server and from the disk. An artist with neither option (folder kept), with files (folder gone), with the exclusion (one more on the list; an artist can still be added by hand). An album: the count falls by one | Both | Pass |
| System | Status, root folders, running commands (39 and 42), scheduled tasks (10), updates (5; 2.0.7 lists 3.1.6.5079 as available), events (50), health (none on 3.1; "New update is available" on 2.0.7), disk space (2) | Both | Pass |

Seen and not filed: Lidarr 2.0.7.3849 lists the folders of `/` for `filesystem?path=/music` (no trailing slash) and the folders of the music folder for
`/music/`; the app adds the slash and was not affected.

#### Not run in round 3

- **Every screen, the release build, an emulator and a phone**; TalkBack, 200% and 300% text, the dark and true black themes. The device checklist below
  is the list of what a person has to run.
- **A real indexer and a real download**: the torrents were complete on disk before Lidarr saw them, so a download that transfers, a slow one, a failed one,
  a download client that is down, and Lidarr's decision on real releases were not seen.
- **An announced album** (Unreleased, the calendar's coming up, Home's Upcoming), notifications and the background checks, Home.
- **Versions**: 2.0.0 to 2.0.6, the 2.x lines between 2.0.7 and 3.1.5, 3.2 and 4.0 prereleases, and a Lidarr below 2.0.
- **Connect**: HTTPS, a self-signed or changed certificate, a proxy or a sub-path, basic authentication, a slow or cut answer, a restart, a locked database,
  a non-Lidarr JSON answer.
- **Manual import**: the replacement of files on 3.1, a mix of releases of one album, a folder of many files, the recycle bin set, files of two artists.
- **Library commands**: Search all missing. **Import lists** with real data, and a Lidarr with an artist of 500 or more.
- **Real audio**: bit depth, lossless files and the quality cutoff flag of a file, a release group and a scene name.
- **Notifications and Home** use the same adapters as the history, queue and health reads above and were not run as features.

## Lidarr: a monitor option monitors the artist (#594)

The fix is in v0.9.0-beta.1. Recorded on 2026-12-13 (UTC) for [#594](https://github.com/arr-client/arr-client/issues/594), over plain HTTP
(`X-Api-Key`, no app code) against two throwaway containers: Lidarr **2.0.7.3849**
(`lscr.io/linuxserver/lidarr:2.0.7.3849-ls153`) and **3.1.6.5079** (`3.1.6.5079-ls50`), each with one artist
added from Lidarr's own metadata service (Portishead, three albums, monitor All). The containers, volumes and
the 2.0.7 image were removed afterwards. Not run: any other version, an artist with files, and the app on a
screen.

What Lidarr's source says (read, not run; `v2.0.7.3849` and the current default branch, the controller
`AlbumStudioController.UpdateAll` and `AlbumMonitoredService.SetAlbumMonitoredStatus` are the same in both):
the body is `{"artist": [{"id": n, "monitored": bool?}], "monitoringOptions": {"monitor": ...}, "monitorNewItems": ...}`.
A `monitored` in an artist element sets that artist's monitored flag; then, whatever it said, the option `none`
sets the artist to unmonitored; the albums follow the option; the artist is saved. Lidarr's own page sends
`monitored` only when its toggle is changed.

Raw requests and what the server read back (identical on both versions):

| Request body (`POST /api/v1/albumstudio`, answer 202 `{}`) | Artist read | Albums monitored |
|---|---|---|
| artist monitored at the start | `monitored: true` | 3 of 3 |
| `{"artist":[{"id":1}],"monitoringOptions":{"monitor":"none"}}` | `monitored: false` | 0 of 3 |
| then `{"artist":[{"id":1}],"monitoringOptions":{"monitor":"all"}}` (what the app sent: the defect) | `monitored: false` | 3 of 3 |
| then `{"artist":[{"id":1,"monitored":true}],"monitoringOptions":{"monitor":"all"}}` | `monitored: true` | 3 of 3 |
| after None again, with `monitored: true`: existing / missing / latest / first / future / all | `true` each | 0 / 3 / 1 / 1 / 0 / 3 of 3 |
| `none` with `monitored: true` | `monitored: false` | 0 of 3 |
| `all` with `monitored: false` | `monitored: false` | 3 of 3 |
| `all` with `monitored: true` on an already monitored artist | `monitored: true` | 3 of 3 |
| `monitored: "yes"` | 400 problem details | not changed |
| an artist id that does not exist, `monitored: true` | 500 | not changed |

So `monitored: true` per artist in `artist[]` is accepted by both versions, every option but None leaves the
artist monitored with it, and None unmonitors the artist whatever else is sent. Owner decision: the app sends
`monitored: true` with every option but None (the monitor option of an artist in the edit sheet), and the
sheet says, under the chosen option and before Apply, that the option also monitors the artist when the artist
is unmonitored ([decision](decisions/2026-12-13-lidarr-monitor-option-monitors-the-artist.md)). The app's
bulk monitoring of a selection follows the same rule from #648 ([record](#lidarr-bulk-monitoring-monitors-the-artists-648)).

Fixtures, in `packages/modules/lidarr/test/fixtures/2.0.7.3849` and `.../3.1.6.5079`, sanitised with
`tool/sanitize_fixture.dart` (closed allow-list): `artist_after_none.json`, `artist_after_none_then_all.json`
(the defect), `artist_after_monitoring_all.json` and `albumstudio_refused_monitored.json`.
`test/contract/monitor_artist_test.dart` replays them for both versions: after None and then All the artist
reads `monitored: true`.

## Lidarr: bulk monitoring monitors the artists (#648)

The change is in v0.9.0-beta.1. Recorded on 2026-12-14 (UTC) for
[#648](https://github.com/arr-client/arr-client/issues/648), over plain HTTP (`X-Api-Key`, no app code)
against two throwaway containers: Lidarr **2.0.7.3849** (`lscr.io/linuxserver/lidarr:2.0.7.3849-ls153`) and
**3.1.6.5079** (`3.1.6.5079-ls50`), each with three artists added from Lidarr's own metadata service
(Portishead, Massive Attack, Tricky; 3, 5 and 14 albums; monitor All). The containers, config folders and
the 2.0.7 image were removed afterwards. Not run: any other version, an artist with files, and the app on a
screen against these servers.

Artist 1 stayed monitored; artists 2 and 3 were set to None (so unmonitored). Then one request for all three
(`POST /api/v1/albumstudio`, answer 202 `{}`), identical on both versions:

| Request body, artists 1, 2, 3 | Artists read (monitored) | Albums monitored (1, 2, 3) |
|---|---|---|
| `monitored` absent, option `all` (what the app sent: the defect) | true, false, false | 3, 5, 14 of 3, 5, 14 |
| `monitored: true` on each, option `all` | true, true, true | 3, 5, 14 |
| `monitored: true` on each, after None for 2 and 3: existing / missing / latest / first / future | true, true, true | 0 / all / 1 / 1 / 0 for each artist |
| `monitored: true` on each, option `none` | false, false, false | 0 |
| `monitored: true` on each, option `all`, after that None (all three unmonitored) | true, true, true | 3, 5, 14 |

So an artist that was already monitored is not harmed, and every selected artist reads monitored after any option
but None. Owner decision: bulk monitoring follows the rule of the artist's edit sheet
([decision](decisions/2026-12-14-lidarr-bulk-monitoring-monitors-the-artists.md)).

Fixtures, in `packages/modules/lidarr/test/fixtures/2.0.7.3849` and `.../3.1.6.5079`, sanitised with
`tool/sanitize_fixture.dart` (closed allow-list): `artist_monitored_before_bulk.json`,
`artist_unmonitored_before_bulk.json`, `artist_monitored_after_bulk.json` and
`artist_unmonitored_after_bulk.json`. `test/contract/monitor_bulk_test.dart` replays them for both versions.

## Lidarr: albums by type in Statistics (#660)

The change is in v0.9.0-beta.1. Recorded on 2026-12-15 (UTC) for
[#660](https://github.com/arr-client/arr-client/issues/660), over plain HTTP (`X-Api-Key`, no app code) against two
throwaway containers: Lidarr **2.0.7.3849** (`lscr.io/linuxserver/lidarr:2.0.7.3849-ls153`) and **3.1.6.5079**
(`3.1.6.5079-ls50`), each with one artist added from Lidarr's own metadata service (30 albums; metadata profile
limited to Album, EP and Single, official releases; monitor none). The containers and their volumes were removed
afterwards. Not run: any other version, an artist with files, a library of thousands of albums, and the app on a screen
against these servers.

`GET /api/v1/album` with no parameter answers every album of the library in one request on both versions, an empty
list on an empty library, each album with `albumType`. 30 albums were 291 KB sanitised (about 10 KB each, the releases
are embedded), so a library of several thousand albums is tens of MB (a synthetic body of 6,000 albums, compact, is 35 MB; unmeasured on a real library); the app refuses an answer over 64 MiB and says so
on that card only. Counts on both versions: Single 16, EP 12, Album 2.

Fixtures, in `packages/modules/lidarr/test/fixtures/2.0.7.3849` and `.../3.1.6.5079`, sanitised with
`tool/sanitize_fixture.dart` (closed allow-list): `album_library.json`. `test/contract/album_types_test.dart` and
`versions_test.dart` replay them. [Decision](decisions/2026-12-15-lidarr-statistics-albums-by-type.md).

## Lidarr 2.0.7.3849 contract fixtures

Recorded on 2026-12-07 (UTC) for [#414](https://github.com/arr-client/arr-client/issues/414), from a
throwaway container of `lscr.io/linuxserver/lidarr:2.0.7.3849-ls153` with a throwaway qBittorrent 4.4.5, an
nginx serving a fake Torznab feed and a made-up torrent, and generated MP3 stand-ins; the real metadata
service answered the lookups. Every body was sanitised with `tool/sanitize_fixture.dart` and is in
`packages/modules/lidarr/test/fixtures/2.0.7.3849` (68 files). The containers, volumes, network and the
images were removed afterwards.

One of the files, `artist_waiting_unreleased.json`, was recorded later, on 2026-12-08 (UTC), for
[#452](https://github.com/arr-client/arr-client/issues/452), from another throwaway container of the same
image: one artist added with the monitor option Latest, then the release date of the monitored album moved
ahead by editing the server's database, as a stand-in for an announced album. It is the artist list after a
restart, sanitised the same way; the container was removed afterwards.

`packages/modules/lidarr/test/contract/versions_test.dart` runs the module's adapters over those
recordings: the probe; the library (artists, albums, tracks, files, root folders, profiles, tags); search
and lookup by id; the queue and its manual import (candidates, choices, reprocess, import); history, the
history of an artist and of an album, history since, the blocklist; the calendar; Wanted (missing and
cutoff); health and disk space; the releases of an album and of an artist; and every write the module
makes (add of an artist and of an album of a new artist, edit, set monitored, the bulk editor, the seven
monitor options, delete of an artist and an album with each flag, delete of a track file, queue removal
and grab, mark failed, unblock, grab a release, each command). Every request passes the module's
closed allow-list, and each write is compared with the body the 3.1.6.5079 tests expect.

Differences between 2.0.7.3849 and 3.1.6.5079 seen in the recordings, none of which breaks the app:

- In `artist.json` and `artist_1.json` an artist has no `lastAlbum` and no `nextAlbum`; the artist page leaves
  the two facts out (the reader already treats them as optional). `artist_waiting_unreleased.json` has both.
- An album has no `lastSearchTime` (the field is read as absent) and carries `grabbed`, which 3.1.6 does
  not; a Wanted list sorted by `lastSearchTime` is accepted by 2.0.7.3849 and answers 200.
- A queue entry has no `added`, `trackFileCount`, `trackHasFileCount` or
  `downloadClientHasPostImportCategory`; the queue details leave the added time out.
- A history event's `data` has fewer keys (`indexerFlags`, `message`, `reason`, `releaseGroup`,
  `releaseSource`, `size` seen on 3.1.6 only); a release has no `indexerFlags`, `releaseGroup`; a track
  file has no `indexerFlags`; a quality definition has no `preferredSize`; the system status has no
  `isContainerized`.
- A command body carries `completionMessage`, which the 3.1.6.5079 recordings do not; the reader does not
  use it.
- Adding an album that the server already holds answers 409 with `{"message": "constraint failed ..."}`
  (a unique constraint on `ForeignAlbumId`), where 3.1.6.5079 answers 400 with an `AlbumExistsValidator`
  refusal; both read as a conflict.
- Adding an artist with a root folder the server does not hold is accepted by 2.0.7.3849 (201, the
  folder is made); 3.1.6.5079 refuses it with `RootFolderExistsValidator`. The app only sends the root
  folders the server listed.
- A refused monitor option and a refused `monitor` in an add answer 400 in the problem details form on both
  versions, and the module reads both as a refusal.
- The stored artist has an empty `images` list in this recording (the image service had no art for it), so
  the artist has no cover; lookups carry images. This is the state of the server, not a difference of the
  version, and the reader shows no cover without failing.
- Unknown ids answered as on 3.1.6.5079: 404 for an artist, a command, the history of an artist and the
  track files of an album; 500 "Expected query to return 1 rows but returned 0" for the editor, the studio
  and the bulk delete. The sanitiser redacts that message, so the recordings cannot carry it.

Round 3 (2026-12-10 UTC, [#414](https://github.com/arr-client/arr-client/issues/414)) recorded new bodies from a throwaway container of the same image, with a
qBittorrent 4.4.5 and a fake Torznab indexer, sanitised with `tool/sanitize_fixture.dart` and never written by hand, for what the 2.0.7.3849 set did not
have: `rename_preview_artist` and `rename_preview_empty`, `retag_preview_artist` and `retag_preview_empty`, `rename_command_files` and
`retag_command_files` (the commands of [#446](https://github.com/arr-client/arr-client/pull/446)), `trackfile_editor_accepted` (the answer of the quality
write of [#456](https://github.com/arr-client/arr-client/pull/456)), `system_task`, `update_list`, `log_info` and `command_list` (the system screens), and
`importlist` (empty). `packages/modules/lidarr/test/contract/recorded_2_0_7_files_test.dart` reads each through the module's adapters. 3.1.6.5079 already
had every one of these (recorded for the pull requests named), and no new recording of it was needed. The containers, volumes and the network were removed
afterwards.

Not recorded and not claimed: a queue entry that downloads (the torrents had no peers), a failed or a
blocked download client, history pages past one, the event kinds retagged, renamed and ignored, cutoff-unmet
albums (the recording has none), an album that was really announced (the one with a release date to come was
made by editing the database), Lidarr 2.0.0 to 2.0.6, a Lidarr between 2.0.7 and 3.1.6, and every screen,
emulator or phone.

## Lidarr screens: device checklist

**Nobody has run this list.** Every box is unchecked and no result is recorded. The Lidarr screens were
tested at widget level over recorded fixtures and with fakes.
[Round 3](#round-3-the-whole-lidarr-module-on-main-against-both-versions) ran the app's adapters for every request these steps send, on both versions, and
opened no screen; it is not a result for any box here.
[Round 2](#round-2-the-lidarr-work-merged-since-round-1-and-a-first-look-at-the-screens) opened most of them
once on an emulator (light theme, default text size, no TalkBack); that is not a result for any box here.
What was [merged after it](#after-round-2-merged-without-an-emulator-run) has not been opened on an
emulator at all.
What Lidarr offers and what is missing is in [lidarr-parity.md](product/lidarr-parity.md).

How to run it: a release build of the commit that is tagged, a Lidarr 3.1.6.5079 and a Lidarr 2.0.7.3849
with a few artists of mixed state (one with every track on disk, one with some tracks on disk, one missing
and monitored, one unmonitored, one with a stalled download in the queue, one with a download that Lidarr
will not import, one with a tag, one with an album that is not out yet), a root folder with the folder of
an artist that is not in the library, and an import list. The steps and the words for **Light, dark and
true black**, **TalkBack** and **200%** are those of the Sonarr checklist above. State must always be a
word and an icon as well as a colour. Write the date, device, Android version, Lidarr version and the
commit beside a box when you tick it; leave the box empty if you did not run the step.

Do not read a box here as a result. A step that fails is a new issue, not an edit of this list. Known
problems that a step can meet: a manual import that replaces files whose names are already taken in the artist folder can delete the old files and import
nothing, on 2.0.7 and 3.1.6.5079 ([#593](https://github.com/arr-client/arr-client/issues/593)), a monitor option applied after None leaves the artist unmonitored
([#594](https://github.com/arr-client/arr-client/issues/594), fixed in the app afterwards, [the record](#lidarr-a-monitor-option-monitors-the-artist-594)), monitoring an album from the artist or album page while Lidarr does the first
scan of a new artist is undone by Lidarr when the scan ends, and
[#660](https://github.com/arr-client/arr-client/issues/660) (albums by type was built; it asks for every album at once, see [the record](#lidarr-albums-by-type-in-statistics-660)).

### Lidarr: what is left to run

All 45 steps below are unchecked. On a phone, with a release build of the tagged commit, a Lidarr 3.1.6.5079
and a Lidarr 2.0.7.3849, the order that covers the most with the fewest steps is:

1. **Lidarr page**, **Music library**, **Sort, filter and display**, **Artist posters and covers**,
   **Artist page**, **New albums fact**, **Previous and next artist**, **Filter the albums**, **Album page**, **Old or failed read on the artist and album pages**, **Albums below the cutoff**, **Track file card**.
2. **Monitoring**, **Search automatically and interactive search**.
3. **Search and add an artist**, **Add an album**, **Search for it now**, **Add an album during the first
   scan**, then **Edit artist** and **Delete** on an artist you can lose.
4. **Queue**, **Manual import** (one download that Lidarr will not import), **History and blocklist**, **History album covers**.
5. **Wanted**, **Calendar**, **Recently added after a multi-album import**, **Home and health**, **Notifications**, **Retry after a lost network**.
6. **Selection**, **Selection actions**, **Server commands**.
7. **Change quality**, **Change edition**, **Preview rename**, **Preview retag**, **Delete a track file**,
   on files you can lose.
8. **Statistics**, **Status, scheduled tasks, updates, events**, **Import existing artists**, **Import
   lists**.
9. **TalkBack** and **200%** on every step that names them, once, on the phone.

The steps that only a real server can answer, and that no widget test stands in for, are **Monitoring**,
**Add an album**, **Search for it now**, **Add an album during the first scan**, **Edit artist**, **Delete**,
**Selection actions**, **Server commands**, **Manual import**, **Import existing artists**, **Change quality**, **Change edition**, **Preview
rename**, **Preview retag** and **Delete a track file**.

### Lidarr page and library

- [ ] **Lidarr page.** Open Lidarr from the services strip at the bottom of Home (Home has no tiles since discovery-first slice 6). Expect Needs attention (only when something needs it),
  Upcoming releases with album covers, Downloading now with live progress, Recently added, This week, Your
  music and the shortcuts. Pull to read again; a part that fails says so and offers **Retry**. Themes: [ ],
  [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Missing shelf.** With a Lidarr that has released albums it does not have, open its page on a
  320 dp phone. Expect a Missing block after Downloading now with up to 8 red cards (square cover,
  "Artist - Album", the year, "N of M tracks on disk", the word Missing), the total, and **See all
  missing** opening Wanted. Tap **Search** under a card: expect a message that Lidarr accepted a search
  for that album and the button to read Searching meanwhile. Turn third-party artwork off in Settings:
  expect placeholders. With nothing missing the block is not there. Themes: [ ], [ ], [ ]. TalkBack: [ ].
  200%: [ ]. 300%: [ ].
- [ ] **Music library.** Open the Library and its Music tab. Expect one tile for each artist with its
  state in an icon, a word and a colour (Downloaded, Partly downloaded, Missing, Unmonitored, Unreleased,
  Downloading, Needs attention), Continuing or Ended, and the tracks you have of the tracks wanted. An
  artist whose download stalls reads Needs attention. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Sort, filter and display.** Each sort key in both directions; the quick filters (Monitored,
  Missing, Continuing, Ended); filters on artist type, genre, metadata profile, quality profile and tag;
  each display option. What you chose is kept after leaving. Filter chip labels wrap and none is cut off.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Artist posters and covers.** On 2.0.7, an artist in the library shows its poster, or the placeholder
  when the server holds none; the queue, Recently added and Downloaded today show album covers. Themes:
  [ ], [ ], [ ].

### Artist and album

- [ ] **Artist page.** Open an artist. Expect the header with a bar and "N of M tracks on disk" (green when every track has a file, orange otherwise, hidden without tracks), the monitored switch, **Search automatically**,
  **Interactive search**, the overview, type, status, genres, rating, next and last album where the server
  sends them, quality profile, metadata profile, tags, path, the links, the discography grouped by type
  with each album's secondary types, date, track count, state, monitor switch and search button, and the
  history. More than six links are behind **Show N links**. The three-dot **More actions** button has Edit
  artist, Refresh metadata, Rescan files, Preview rename, Preview retag and Delete artist. A part that
  cannot be read says so and offers **Retry**. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **New albums fact.** On three artists set to All new albums, Only newer albums and No new albums in
  **Edit artist**, open each. Expect under Details a fact **New albums** with those words; for No new
  albums an orange chip with a warning icon, the sentence that new albums will not be monitored so will
  not reach Wanted, and an **Edit artist** button opening the edit sheet. After saving a change the fact
  shows the new words without reopening the page. With the server stopped, open the page from the saved
  copy: the words stay, the saved notice shows the age and **Edit artist** is off. Themes: [ ], [ ], [ ].
  TalkBack reads one item such as "New albums: No new albums, warning": [ ]. 200%: [ ].
- [ ] **Previous and next artist.** Open the Music tab once, then an artist in the middle, the first and
  the last. Expect **Previous artist** and **Next artist** under the header, in sort name order, left out
  at the ends, each opening the neighbour with Back returning to where you came from; a phone that never
  opened the library shows none. Themes: [ ], [ ], [ ]. TalkBack names the artist: [ ]. 200%: [ ].
- [ ] **Albums as covers.** On an artist with a few albums, tap **Covers** level with the first group
  heading. Expect the same groups as a wall of square covers (two columns on a narrow phone, more on a
  tablet, fewer at large text), each with its title in full, the year, the state as an icon, a word and a
  colour (Missing red, Downloading purple, Downloaded green), and a thin bar of the tracks on disk; a tap
  opens that album, and the three-dot button on a cover has the monitored switch and the search for that
  album. **List** goes back, and the choice is still there after the app is closed and the artist opened
  again. With artwork switched off the covers show a placeholder. Themes: [ ], [ ], [ ]. TalkBack reads
  the album, type, year, state and tracks as one button: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Filter the albums.** On an artist with many albums of mixed state, look at the chips above the
  discography. Expect All, Missing, Monitored and Unmonitored, each with its count ("Missing 4"), at least
  48 dp high and wrapping at large text with no word cut off. Tap **Missing**: the chip turns red with an
  icon and the word, only the released, monitored albums that lack tracks stay, a group with none is left
  out, and a line says "N of M albums". Missing also lists partly downloaded and downloading albums (orange and purple rows, not red), so it can hold more than the server's Wanted list for that artist. The same in the wall of covers. A filter that matches nothing says
  "No missing albums" with **Show all**; with the server stopped and the page showing saved data it says
  the albums may be out of date instead. Open another artist: it starts on All. Themes: [ ], [ ], [ ].
  TalkBack reads each chip with its count and whether it is selected: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Album page.** Open an album. Expect a link to its artist, the monitored switch, the search and
  interactive search, "N of M tracks on disk" with a bar under the header (green when complete, orange otherwise, hidden without tracks), Details (genres, rating, total length, edition in use, disambiguation
  and secondary types, where the server sends them), the links, **Change edition** when there is more than
  one edition, the tracks by disc with number, length and state, and the history of the album. Themes: [ ],
  [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Old or failed read on the artist and album pages.** Open an artist and an album, go back, stop
  Lidarr (or turn the phone offline) and open them again. Expect at the top a dim dot and "Read at"
  with the time, spoken by TalkBack as "Last read at" and the time without being announced, the line
  "Showing what was saved. Changes are off until it is read again.", a cloud icon with the reason in
  grey text (announced once) and a **Retry** of at least 48 dp; no red, no grey strip, the saved
  albums or tracks still shown and the monitor switch, the searches and the edits off. Start Lidarr and
  tap **Retry**: the stamp goes. With only the albums, tracks or history failing, that section says
  "Albums could not be read. Try again." (or the tracks or history) with its own Retry. Themes: [ ], [ ],
  [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Track file card.** A track with a file shows whether the quality cutoff is met (icon and words),
  quality, codec, bit rate, sample rate, bit depth, channels, size, date added, release group, scene name
  and path, leaving out what the server does not send, with **Change quality** and the delete button.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Albums below the cutoff (#780).** Open an album on disk with at least one track file below the
  quality cutoff: under the state line an orange line with an upgrade icon says "N of M files below the
  quality cutoff", with **Search for upgrades**, which sends one album search and says it was accepted;
  the green Downloaded stays. An album whose files all reach the cutoff shows no line; while the tracks
  load, or when they cannot be read, there is no line either. At 320 dp and at 200% and 300% text the
  line wraps. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the line is one item with the count, the button reads
  "Search for upgrades, Artist - Album"). 200%: [ ].
- [ ] **Change quality.** **Change quality** on a file card, then another quality: it asks first, naming the
  track; cancelling sends nothing. After it the server holds the new quality and the file on disk is
  unchanged. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Change edition.** On an album with several editions, **Change edition**: **Let Lidarr switch
  editions** is off to start with, and the question says the files are matched again and what can happen to
  one that does not match. Cancelling sends nothing. After it the server uses the chosen edition, no file
  was moved, and the app shows which tracks still have a file. Use an album you can lose. Themes: [ ], [ ],
  [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Preview rename.** From **More actions** on an artist and on an album, with files whose names differ
  from Lidarr's naming format: each file shows its current and new path and starts ticked. Untick one and
  rename: it asks with the count and says the app cannot undo it, shows progress and the outcome, and only
  the ticked files change on disk; with nothing to change it says "Nothing to rename". If the files change on
  the server while the list is open, nothing is sent. Use files you can lose. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Preview retag.** The same for **Preview retag**: each file shows the tags with their old and new
  values and starts ticked; the question says the audio files are rewritten and that the app cannot undo it;
  after it the tags of the ticked files are changed and they are no longer listed ("Nothing to retag" when
  none is left). Use files you can lose. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Delete a track file.** On a track with a file, **Delete file** names the track, says the track
  stays in the library and that the server may download it again when its album is monitored, and asks
  first; cancelling sends nothing; after it the file is gone on the server. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].

### Actions

- [ ] **Monitoring.** Switch an artist and an album off and on, from the artist page's rows and from the
  album page; each says what it did and the server holds it. Choose a monitor option for an artist and
  expect the albums to be monitored as the option says (All, Future, Missing, Existing, First, Latest,
  None). On an unmonitored artist, every option but None shows "also monitors the artist" before Apply
  and the artist reads monitored afterwards. Select two artists, one unmonitored, open Monitoring and choose
  All albums: the sheet and the confirmation say "also monitors 1 unmonitored artist", and after Set monitoring both artists read
  monitored. Themes: [ ], [ ], [ ]. TalkBack: [ ].
- [ ] **Search automatically and interactive search.** Search for an album; one search is sent. In the
  interactive search of an album and of an artist, expect each release with its quality, size, seeders,
  age and rejections ("Wrong album", "Release in queue already meets cutoff"); a rejected release asks again
  before it is grabbed. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Edit artist.** The three-dot **More actions** button, then **Edit artist**: quality profile,
  metadata profile, tags and Monitor new albums; only the fields you change are sent. There is no path or root folder field. Changing the
  metadata profile asks first and says that Lidarr removes albums; do not confirm it on an artist you
  cannot lose. Check on the server that nothing else of the artist changed. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **No change while Lidarr refreshes the artist (#495).** Start **Refresh metadata** on an artist and, while it is queued or running, switch
  the artist or an album off, choose a monitor option, edit the artist and change an edition. Expect each to send nothing, to say that Lidarr is
  refreshing and to ask you to try again, and a selection of artists that includes the refreshing one to be refused whole. After the refresh has
  ended the same changes are sent. Not tried on 2.0.7.3849 by the builder. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Delete.** **Delete artist** and **Delete album** name the item, have Delete files and the import
  exclusion off until chosen, and cancelling sends nothing; the item leaves the library and, with Delete
  files, the folder is gone. Use an artist you can lose. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Selection.** Select several artists: edit monitoring, quality profile and tags, and search; the
  result is on the server. There is no path or root folder control. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Selection actions.** On two artists, **Monitoring** and **Rename files** ask first (the rename of a
  selection has no preview); **Delete** names the titles, files and size, has Delete files and the exclusion off, and needs
  the tick. Refresh after a delete and expect the artists to stay gone. Use artists you can lose. Themes:
  [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Server commands.** **Update all**, **RSS sync** and **Search all missing** each ask first, show
  progress and outcome, and show as running when the server already runs them. Use a small library.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Search and add

- [ ] **Search and add an artist.** Search for an artist by name. Expect artists and albums as results with
  type, disambiguation, genres, status and rating (albums: artist, year, type, tracks); one already in the
  library says so. Add with a root folder, quality profile, metadata profile, a monitor option (try each),
  Monitor new albums, a tag and **Search for it now** on and off; the artist is on the server as
  chosen. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Add an album.** Add an album of an artist that is not in the library, with monitor "None". Expect the
  artist created and monitored, the album still monitored after a minute and listed in Wanted, and no other
  album of the artist monitored. Themes: [ ], [ ], [ ]. TalkBack: [ ].
- [ ] **Search for it now.** Add an album with the switch on, once of a new artist and once of an artist in
  the library: the server's command list shows one search, for that album only (for the new artist after its
  scan, and none if the album is not released yet). With the switch off there is no search. Themes: [ ],
  [ ], [ ]. TalkBack: [ ].
- [ ] **Add an album during the first scan.** Add an album of a new artist with many releases, then at once
  add a second album of that artist. Expect the app to say that Lidarr is still scanning the artist and that
  nothing was sent, and the server to hold no change for the second album. When the scan has finished, add it
  again, or monitor it if Lidarr lists it by then, and expect it to stay monitored. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].

### Activity, Wanted, calendar

- [ ] **Queue.** With Lidarr downloads in the queue, each entry names the artist and album with its cover
  and shows release name, quality and progress; one that cannot be imported says it needs a manual import.
  **Remove** asks what to do with the client's copy and whether to block. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Manual import.** Open the entry that Lidarr will not import. Expect the files, each matched to an
  artist, album and tracks, the rejections, and a confirmation that says Lidarr deletes the file each
  chosen track already has (with its extra files) and may remove the whole download; after it the track
  files are on the server. Files matched to different releases of one album cannot be imported together.
  Use a download and tracks you can lose, and note the file names already in the artist folder: on 2.0.7 and 3.1.6.5079 Lidarr deleted the old files and imported
  nothing when the names were taken (the app now warns and reports, it does not prevent it, [#593](https://github.com/arr-client/arr-client/issues/593)). Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **History and blocklist.** History names each event with its album; the event and quality filters
  narrow it; **Mark as failed** asks first and adds a blocklist entry; the blocklist filters by protocol
  and removes an entry after a confirmation. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **History album covers (#778).** Activity, History of a Lidarr service at 320 dp: each event shows the
  square cover of its album beside the event word and its icon in the state colour (Download failed in the
  error colour); an event whose album has no picture keeps its event icon; the album's history shows
  covers too, while an artist's history keeps its event icons where the server sends no album. Switch third-party artwork off: placeholders only, and the server log shows no
  picture request. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the cover is not read, the row reads as before).
  200%: [ ] (and 300%: nothing clipped).
- [ ] **Wanted.** Missing and Cutoff unmet; the sort keys and both directions; monitored or unmonitored;
  **Monitor selected**; search one, several and all. An album that is not out yet does not read Missing.
  On 2.0.7 there is no "Last searched" sort and no row reads "Never searched".
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Calendar.** Albums appear on their release day with cover and state; one that is not out yet reads
  Unreleased. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Recently added after a multi-album import.** Import at least ten albums of ten or more tracks each
  (on 3.1.6.5079 and on 2.0.7.3849), then open Home and the Lidarr page. Expect one tile or card for each
  album, newest first, with its cover, not only the last four or five; the app reads at most 5 pages of
  history. With fewer than ten albums in the last week and more history than five pages hold, a line says
  "Showing the latest N albums. Older albums are not shown." With the server stopped after the first page
  (or a proxy that fails the second), the albums read stay with the age, the failure and **Retry**, never an
  empty list. Pull down reads again. With artwork off: placeholders. Themes: [ ], [ ], [ ]. TalkBack
  reads the line: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Home and health.** No longer applies (discovery-first slices 5 and 6): Home lists no health issues; they are on the Service health page. Was: Home lists the health issues Lidarr reports, in Lidarr's words; a failing read
  says so and offers **Retry**. Themes: [ ], [ ], [ ]. TalkBack: [ ].
- [ ] **Notifications.** After the switches are on, a failed or stuck Lidarr download and an import raise a
  notification that opens the right entry. TalkBack: [ ].
- [ ] **Retry after a lost network.** With Lidarr unreachable, an error banner offers **Retry**. It also reads
  again by itself: every minute while it is shown, when you come back to the app, and when the phone changes
  to another network. TalkBack: [ ].

### Statistics, status, import

- [ ] **Statistics.** Totals, tracks on disk against missing, **Most missing** (ten monitored artists, count in the Missing tone with icon and words, a bar, a row opens the artist, the footer counts what unmonitored artists miss; no card when nothing is missing), artists by quality profile, type and tag, the
  largest artists, **All albums by type** (its own progress and Retry; the figures add up to the albums of the library, monitored or not; a library over the limit reads "too large" on this card only), **Show as table**, and a figure opens the library filtered to it. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Status, scheduled tasks, updates, events.** Each block reads on its own, events filter by level,
  and no control changes the server. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Import existing artists.** The folders that are no artist yet are listed and matched by name; a
  folder with several artists of that name or with none is not ticked; add one. Expect the artist to point
  at its folder, nothing moved or renamed on disk, and no field to type a path. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Import lists.** One read-only row for each list: name, source, automatic add, what it monitors,
  search, profiles and root folder; no address, token or setting, and nothing can be changed. Themes: [ ],
  [ ], [ ]. TalkBack: [ ]. 200%: [ ].

## Readarr and Bookshelf against real servers

Verdict of round 1: **no crash and no defect of the app found, and no data loss caused by the app.** Every
request the app makes behaved as the adapters expect on Readarr 0.4.18.2805 and on Bookshelf 0.4.21.182,
and the places where the servers delete or move files are the ones the app already refuses or warns about.
What the round did find is about the servers, and it shapes what the release says: Bookshelf's name search
failed in this round for every term tried, so adding a title there worked only by id; a manual import
deletes every file the book already had, on both servers; and the server's own rename moves files out of
their book folder while "Rename books" is off. Readarr and Bookshelf are **partly verified**: this round ran
the adapters, not a screen and not a device, and the "Not run" list below is long.

Date: 2026-12-09, from about 07:30 to 08:30 UTC (the container clock). **How it was run**: no emulator and
no APK. The app's own code ran in throwaway Dart tests (not committed): the app's real HTTP client
(`InstanceHttpClient`, the `X-Api-Key` header) behind the module's allow-list client, into the real
`ReadarrModule.probe`, `ReadarrLibraryAdapter` and its shelf (reads, edit, bulk edit, delete, `deleteFile`),
`ReadarrLookupAdapter`, `ReadarrCommandAdapter`, `ReadarrReleaseAdapter`, `ReadarrQueueAdapter` (manual
import included), `ReadarrHistoryAdapter`, `ReadarrCalendarAdapter`, `ReadarrWantedAdapter`,
`ReadarrSystemAdapter`, `ReadarrUnmapped`, `ReadarrFiles` (rename and retag) and `ReadarrBookEditor`
(quality and edition). No request left the module's allow-list. Every result below was read back from the
server by a separate plain request (not from the adapter's own answer), and the files on disk were counted,
sized and hashed inside the containers before and after each phase, unless it says otherwise. Code under
test: main at **4a7d1ca3** (the commit of #511, which added the author and book pages; the adapters of those
pages ran, the pages did not).

Servers, all throwaway containers:

- **Readarr** is **0.4.18.2805** (`lscr.io/linuxserver/readarr:develop-0.4.18.2805-ls157`), the last Readarr
  release. Its stock metadata address (`api.bookinfo.club`) does not resolve, so its hidden Development
  setting was pointed at `https://api.bookinfo.pro` (what the rreading-glasses project says to do). That is
  the **metadata source of every Readarr result below**: real Goodreads-based authors and books (Mary
  Shelley, Frank Herbert, Jane Austen).
- **Bookshelf** is **0.4.21.182** (`ghcr.io/pennydreadful/bookshelf:softcover-v0.4.21.182`), the version
  the app was tested with, left at its default metadata source (also `api.bookinfo.pro`). Its status reads
  `appName` Readarr and `packageAuthor` pennydreadful.
- One qBittorrent **4.4.5** for both (one category for each server) and nginx as a fake Torznab indexer and
  host of made-up `.torrent` files. The indexer returns the same four releases for every query.
- Files were generated: small EPUBs and MP3s with ID3 tags. Real servers added the root folder, the
  download client and the indexer (done through the servers' own API, not through the app, which cannot do
  it).

Containers, volumes, the network and the qBittorrent image were removed afterwards, and so were the scratch
files.

### Results

Every action below was read back from the server unless it says otherwise. "Both" is Readarr 0.4.18.2805
and Bookshelf 0.4.21.182.

| Area | Check | Versions | Result |
|---|---|---|---|
| Connect | `probe`: the version it reports equals `system/status` | Both | Pass: 0.4.18.2805 and 0.4.21.182 accepted (minimum 0.4, tested 0.4.21.182) |
| Connect | A wrong API key; a closed port; the address of qBittorrent; a wrong sub-path | Readarr | Pass: `AuthFailed`, `Unreachable`, `AuthFailed` (not "Not a Readarr server"), `ProxyInterception` (the HTML page). Bookshelf: its status was read, its failure classes were not repeated |
| Search | Name search of "mary shelley" (4 authors, 4 books) and "dune" (2 authors, 5 books); `work:<id>` finds the author and the book; `author:<id>` finds the author and 160 books | Readarr | Pass, with the metadata source above |
| Search | Name search of "mary shelley", "dune" and an ISBN | Bookshelf | **Failed for every term**: `ServerError`, shown with the hint that the metadata source may be the cause. The server's log: a 403 from its Goodreads call, and "Invalid response received from Goodreads". `author:<id>` and `work:<id>` worked. No 429 or 503 was seen in this round; what the earlier note recorded as 429/503 was not reproduced |
| Search | The metadata source made unreachable, and the stock address (does not resolve) | Readarr | Name search is an empty answer, and the app says the source may be the cause; `work:<id>` and an add of a new author are a `ServerError` with the same hint; with the source restored, the search worked again |
| Search | The same, source unreachable | Bookshelf | Name search, `work:<id>` and the add: `ServerError` with the hint |
| Search | `author:<id>` for an author the library already holds | Readarr | Server behaviour: 500 "Sequence contains no matching element" (its search controller); the app shows the metadata hint, which is not the cause. Bookshelf answers it |
| Add | The add options: quality profiles (eBook, Spoken), metadata profiles (Standard, None), root folder, tags; the seven monitor options and the three "monitor new books" options | Both | Pass |
| Add | Add the author Mary Shelley with monitor none: not monitored, the folder under the root folder, profiles 1 and 1, new books "all", 27 books of which 0 monitored | Both | Pass |
| Add | The same candidate added a second time | Both | Pass: `Conflict` |
| Add | Add the book "Dune" of an author not in the library with "Only this book": the author Frank Herbert and 44 books were created, only Dune monitored | Both | Pass |
| Library | The author list, the shelf of 71 books, one author, its books (title, monitored, profile, path, size equal the raw record), the cached list, the book states (Unmonitored, Missing, Downloaded) | Both | Pass |
| Library | The files of a book read as EPUB and MP3 with their size | Both | Pass |
| Commands | "Rescan files" (the `RescanFolders` command): accepted, completed; `Frank Herbert - Dune.epub` was matched, `Frankenstein - Mary Shelley.epub` and untagged files with other names stayed unmatched | Both | Pass. Readarr matches untagged files by file name only in the form "Author - Title" |
| Commands | Search for an author and for a book, "Update all", RSS sync, "Search all missing": started, running, completed | Both | Pass |
| Monitor | The author switch and the book switch: only that field changed | Both | Pass |
| Monitor | The seven monitor options on an author with 27 books and no files: All 27, None 0, First 1, Latest 1, Existing 0, Missing 27, Future 0 | Both | Pass, identical |
| Edit | Quality profile, tags and "monitor new books" (none, new, all): only those fields differ, changed back | Both | Pass |
| Bulk | The author editor for two authors (monitored, profile, tag added and removed) and bulk monitoring of books: only the fields sent moved | Both | Pass |
| Rename | "Preview rename" and the bulk rename while "Rename books" is off | Both | Pass: `RenamingRefused`, nothing sent. The server's own preview, called by hand with renaming off, would take the EPUB out of its book folder into the author folder |
| Search | Interactive search of a book: 4 releases from the fake indexer; guid, indexer, title, size, quality, seeders and every rejection equal `GET release`; the rejections included "Unknown Author" | Both | Pass |
| Search | Grab of a release the server does not allow (download-allowed false) | Both | Pass: the app lets it through, the server accepted it, qBittorrent holds it in the instance's category |
| Queue | The queue: title, download id, book, author, quality, size, client, protocol equal the raw entry. A stalled entry reads warning, downloading, "The download is stalled with no connections". A completed entry the server could not match reads import blocked and needs a manual import ("Couldn't find similar book" on Readarr) | Both | Pass |
| Queue | Remove one entry with the client's copy kept and no block; remove one with the torrent removed and the release blocked; two entries that share one download id vanish together, so removing the second is `NotFound` | Both | Pass |
| History | The first page, the history of a book and of an author, `eventsSince`, `importsSince`, the event filters: counts, titles and book equal the raw events | Both | Pass |
| History | "Mark as failed" on a grabbed event: a `downloadFailed` event and a blocklist entry ("Manually marked as failed", torrent) | Both | Pass. The server left the queue entry and the torrent in qBittorrent; removing them takes the queue's own action |
| Blocklist | The list, the protocol filter (torrent 1, usenet 0), removing one entry | Both | Pass |
| Manual import | The candidates of the import-failed entry equal `manualimport?downloadId=`; before an author and a book are chosen the file has no match; the 9 qualities; reprocess | Both | Pass. On Readarr the reprocess rejection read "Book match is not close enough: 52.1 % vs 80 %" and the app still offers the import. On Bookshelf: "Has the same filesize as existing file", or "Not an upgrade for existing book file(s)" |
| Manual import | The import ("Manually imported 1 files"): the file was **copied** (the download stays) into the **author folder**, under the download's own name (no rename), not into a book folder | Both | Pass |
| Manual import | **Data safety: importing a file into a book that already has files deleted every file the book had**: on Readarr the EPUB and the retagged MP3, on Bookshelf both MP3s, of the same book. The history shows `bookFileDeleted`; no recycle bin was on | Both | The app's warning names exactly this; this round confirms it on both servers. The import also changed the book's monitored edition and title to the edition chosen from the reprocess answer (the behaviour #483 documents) |
| Wanted | Missing and Cutoff unmet, the four sort keys (release date, title, author, last search) in both directions, monitored and unmonitored: 32 lists, each in the order and with the count the server gives | Both | Pass. "Monitor selected" off and on works |
| Calendar | October to November 2025 with unmonitored shown (2 events) and without (0): equal to `calendar`; the window "next 30 days" held no book, so Home's "Coming up" was not exercised | Both | Pass |
| Home | Recently added and Downloaded today | Both | Pass |
| System | Health (no issue), disk space, root folders, status, scheduled tasks, 5 updates, events | Both | Pass |
| Import lists | The reader read three lists made through the server's API: Goodreads List (a Goodreads source), LazyLibrarian (another source) and, on Bookshelf only, Hardcover; each with its source, whether it adds by itself, what it monitors, whether it searches, profiles and folder. Nothing was synced | Both | Pass for the reader. A list that imports was not run |
| Unmatched files | The list of unmatched files equals `bookfile?unmapped=true`; matching `Frankenstein - Mary Shelley.epub` to a book imported it **in place** (no file moved, and the book's other file stayed linked); deleting one unmatched file removed only that file, and a second delete is `NotFound` | Both | Pass |
| Unmatched files | "Add missing authors" (a rescan with new authors): accepted and completed, but **added no author** for untagged EPUBs, even in a folder named after the author; nothing moved | Both | Seen. The scan check reported no refusal and tag scrubbing off |
| Unmatched files | A root folder that is a Calibre library | Neither | **Not run**: no Calibre library was available, and marking the root folder as one through the API did not take effect. On a normal root folder the scan check read "not refused", "Add missing authors" and a retag were sent |
| Retag | The preview lists Title, Date, Original Release Date, Label, Image Size and Track Count; the run rewrote the MP3 (16 809 bytes to 109 001 on Readarr, to 840 871 on Bookshelf, which put an embedded cover in it); "write tags" was off for existing files and tag scrubbing off | Both | Pass. After a retag the preview of that file still lists differences; it never reads empty |
| Rename | With "Rename books" switched on by hand on the server: the preview lists the files; running it on one EPUB renamed it inside its folder; running it on MP3s moved them into a new book folder | Both | Pass. On Bookshelf the preview gave several files the **same new name** ("... - Frankenstein (1).epub"); running it on all of them moved only the MP3s and **skipped the colliding EPUBs** (nothing overwritten, nothing lost) |
| Quality | The 9 qualities are listed; a file's quality changed from EPUB to MOBI and back | Both | Pass: only the record changed, nothing on disk |
| Edition | "Change edition": the effect the app names (Readarr keeps the files, Bookshelf moves them) was accepted by both; the files and their paths were unchanged | Both | Pass for the request. The link of a file to its edition is not in the file record, so it was **not read back** |
| Delete | A book file: gone from the server and from disk, the other files stayed; the same file again is `NotFound` | Both | Pass |
| Delete | A book with the files kept and the exclusion on: the book is gone, the exclusion exists, the file stays on disk | Both | Pass |
| Delete | An author with the files kept and no exclusion: the author is gone and the files stay; again is `NotFound` | Both | Pass |

Not a finding, but seen: the Readarr queue kept the manually imported entry until its next refresh, and
the server makes no queue entry for a download it already imported under the same download id, so a second
grab of the same release shows nothing in the queue.

Defects of this round, ranked (data loss, wrong data, crash, missing feature, cosmetic): **none of the app.**
Behaviours of the servers that the release notes say, in order of what they could cost:

1. **Data loss (server behaviour, the app warns)**: a manual import into a book that has files deletes
   those files.
2. **Files move (server behaviour, the app refuses)**: the server's rename with "Rename books" off takes
   files out of their book folder; Bookshelf's rename may give two files one name and skips one.
3. **A retag rewrites files** (and may embed a cover), and with tag scrubbing on erases other tags.
4. **No name search on Bookshelf in this round** and no way to tell on stock Readarr whether an empty
   answer means "nothing found" or "no metadata source".

### Not run in round 1

- **Every screen, the release build and any device**: this round ran adapters, not widgets. Nothing was
  looked at, and nothing at 200% text, in the dark theme or with TalkBack. That includes the screens added
  by #482 (the author and book pages, the series order of an author's books).
- **A Calibre library**: the refusal of a retag, of "Add missing authors" and of a rename in a Calibre root
  folder is in the tests against fakes; no Calibre library was on a server.
- **Tagged files**: files with tags that Readarr could match by themselves, "Add missing authors" that adds
  an author, and any file placed in a book folder by the server.
- **Versions**: Readarr 0.4.0 to 0.4.17, 0.4.19 to 0.4.20 on Bookshelf, Bookshelf's `hardcover` image, and
  any other metadata source than `api.bookinfo.pro`.
- **A metadata source that rate limits** (429) or is out (503): the servers' answers in this round were a
  403 behind a Goodreads call on Bookshelf and, with the source unreachable, a connection failure; both
  reach the app as a server error with the hint.
- **Connect and failures** of Bookshelf (a wrong key, a closed port), HTTPS, a self-signed or changed
  certificate, basic authentication, a slow or cut answer, a restart, a locked database.
- **Queue and download**: a download that transfers (the torrents had no source), a failed entry, a download
  client that is down, a recycle bin, rename on import.
- **Import lists**: a list that syncs and adds books; the exclusion of a list's book.
- **Calendar and Home**: a book with a release date to come ("Coming up" on Home).
- **Notifications and the background checks**: the notification engine was not run; only the adapters that
  feed it (`history/since`, health, queue) were.
- **Scale and platform**: libraries of 500 and 1500 authors, other time zones, a physical phone, other
  Android versions, the arm64 APK.
- **Real services**: a real indexer, and a real download of a book.
- **What the app does not offer**: any setting of the server (the metadata source, naming, tag writing,
  the Calibre connection) is changed on the server, and was changed by hand for this round where it says so.

What only a person or a device can check (a physical phone, TalkBack, real indexers, the release-key update
path) is, as for Sonarr and Radarr, not claimed by anything in this section
([the list](#sonarr-what-is-left-for-the-owner)).

## Readarr contract fixtures

The recordings of Readarr 0.4.18.2805 existed already (`packages/modules/readarr/test/fixtures/0.4.18.2805`).
The recordings of Bookshelf 0.4.21.182 held only the status, authors, books, editions and search. This round
recorded 13 more from the Bookshelf container, on 2026-12-09 (UTC), sanitised with
`tool/sanitize_fixture.dart`, in `packages/modules/readarr/test/fixtures/0.4.21.182`: the queue with a
download the server could not import, the files of that download and their reprocess answer, the history,
history since, the blocklist, the files of an author, Wanted (missing and cutoff), the releases of a book,
the rename and retag previews, and the answer to a rescan command.
`packages/modules/readarr/test/contract/bookshelf_activity_test.dart` runs the module's adapters over them:
the queue, the manual import candidates and reprocess, the history and its kinds, history since, the
blocklist, Wanted, the releases and their rejections, the rename and retag previews, and the rescan
command.

Not recorded and not claimed: a download that transfers, a Calibre library, import lists, a book with a
release date to come, the add of an author or a book (the recordings of 0.4.18.2805 hold them), Bookshelf
reads other than those above, and every screen, emulator or phone.

## Readarr screens: device checklist

**Nobody has run this list.** Every box is unchecked and no result is recorded. The Readarr screens were
tested at widget level over recorded fixtures and with fakes. No screen of Readarr was opened on an
emulator in the round above. What Readarr offers and what is missing is in
[readarr-parity.md](product/readarr-parity.md).

How to run it: a release build of the commit that is tagged, a Readarr 0.4.18.2805 and a Bookshelf
0.4.21.182 with a working metadata source (set on the server) and a few authors of mixed state (one with
every book on disk, one with some, one missing and monitored, one unmonitored, one with a stalled download
in the queue, one with a download the server will not import, one with a tag, one with a book that is not
out yet), a root folder with the folder of an author that is not in the library, and an import list. The
steps and the words for **Light, dark and true black**, **TalkBack** and **200%** are those of the Sonarr
checklist above. State must always be a word and an icon as well as a colour. Write the date, device, Android
version, server version and the commit beside a box when you tick it; leave the box empty if you did not run
the step.

Do not read a box here as a result. A step that fails is a new issue, not an edit of this list. Run every
step that moves, rewrites or deletes files on a library you can lose.

### Readarr: what is left to run

All 39 steps below are unchecked. The order that covers the most with the fewest steps is:

1. **Readarr page**, **Books page rails**, **Missing shelf**, **Books library**, **Sort, filter and display**, **Author page**, **New books fact**, **Books as covers**, **Filter the books**, **Previous and next author**, **Book page**, **Books below the cutoff**, **Series of a book**.
2. **Monitoring**, **Search and interactive search**.
3. **Search and add**, **Add a book**, **Search for it now**, then **Edit author** and **Delete** on an
   author you can lose.
4. **Queue**, **Manual import**, **History and blocklist**.
5. **Wanted**, **Calendar**, **Home and health**, **Notifications**.
6. **Selection**, **Server commands**, **Unmatched files**.
7. **Change quality**, **Change edition**, **Preview rename**, **Preview retag**, **Delete a book file**,
   on files you can lose.
8. **Statistics**, **Status**, **Import lists**.
9. **TalkBack** and **200%** on every step that names them, once, on the phone.

The steps that only a real server can answer are **Monitoring**, **Add a book**, **Search for it now**,
**Edit author**, **Delete**, **Selection**, **Server commands**, **Manual import**, **Unmatched files**,
**Change quality**, **Change edition**, **Preview rename**, **Preview retag** and **Delete a book file**.

### Readarr page and library

- [ ] **Readarr page.** Open Readarr from the services strip at the bottom of Home (Home has no tiles since discovery-first slice 6). Expect Needs attention (only when something needs
  it), Upcoming books with covers, Downloading now with live progress, Recently added, This week, Your
  books and the shortcuts. A part that fails says so and offers **Retry**. Themes: [ ], [ ], [ ]. TalkBack:
  [ ]. 200%: [ ].
- [ ] **Books page rails.** Open Readarr from the services strip at the bottom of Home with new books and releases to come. Expect the page
  to start with **Recently added** (books that arrived in the last 14 days) and **Coming soon** as rows of
  covers, each cover with a corner chip that has an icon and a word and a line under the title; a row with
  nothing in it is left out; there is no Needs attention block (a stuck download and a server error are on
  the Service health page in Settings). **See all** opens the library or the calendar. Turn the server off
  and pull down: the rows stay with a dim dot and "Read at" and the reason in words, with **Retry**. With
  third-party artwork off the covers are typographic tiles and the capture shows no image request. Themes:
  [ ], [ ], [ ]. TalkBack: [ ] (each cover read as title, state, line and place). 200%: [ ]. 300%: [ ].
- [ ] **Missing shelf.** With a Readarr that has released books it does not have, open its page. Expect a
  Missing block after Downloading now with up to 8 red cards (portrait cover, "Author - Book", the series
  when known, the release year, the word Missing), the total, and **See all missing** opening Wanted. Tap
  **Search** under a card: expect a message that Readarr accepted a search for that book and the button to
  read Searching meanwhile. Turn third-party artwork off in Settings: expect placeholders. With nothing
  missing the block is not there. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Books library.** Open the Library and its Books tab, with its two views, Authors and Books. Expect a
  tile for each with its state in an icon, a word and a colour. The app remembers the last view. Themes:
  [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Sort, filter and display.** Each sort key in both directions, the quick filters, the facet filters
  and the display options; what you chose is kept after leaving. Filter chip labels wrap. Themes: [ ], [ ],
  [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Author page.** Open an author. Expect the header, the monitored switch, the facts, the books ordered
  **By release date** and **By series** (the series are asked only then; a failure offers **Retry series**
  and keeps the date list), each book with its switch and a search that asks first. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **New books fact.** On three authors set to All new books, Only newer books and No new books in
  **Edit author**, open each. Expect under Details a fact **New books** with those words; for No new books
  an orange chip with a warning icon, the sentence that new books will not be monitored so will not reach
  Wanted, and an **Edit author** button opening the edit sheet. After saving a change the fact shows the
  new words without reopening the page. With the server stopped, open the page from the saved copy: the
  words stay, the saved notice shows the age and **Edit author** is off. Themes: [ ], [ ], [ ]. TalkBack
  reads one item such as "New books: No new books, warning": [ ]. 200%: [ ].
- [ ] **Previous and next author.** Open the Authors tab once, then an author in the middle, the first and
  the last. Expect **Previous author** and **Next author** under the header, in sort name order, left out
  at the ends, each opening the neighbour with Back returning to where you came from; a phone that never
  opened the library shows none. Themes: [ ], [ ], [ ]. TalkBack names the author: [ ]. 200%: [ ].
- [ ] **Books as covers.** Open an author with a few books: the books are already a shelf of portrait
  covers (two columns on a narrow phone, more on a tablet, one at large text), in the order chosen
  (**By release date** or **By series**, with the series name above its covers and the position in the
  series, "2 of 5", under each cover), each with its title in two lines, the year and the state as a small
  chip in the bottom corner with an icon, a word and a colour (Missing red, Downloading purple, Downloaded
  green); a tap opens that book, and a long press or the three-dot button on a cover has the monitored
  switch and the search for that book. **List** switches to rows, and the choice is still there after the
  app is closed and an author opened again. With artwork switched off the covers show a placeholder. Themes: [ ], [ ], [ ]. TalkBack reads the book, author, year
  and state as one button: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Filter the books.** On an author with many books of mixed state, look at the chips above the books.
  Expect All, Missing, Monitored and Unmonitored, each with its count ("Missing 4"), at least 48 dp high and
  wrapping at large text with no word cut off. Tap **Missing**: the chip turns red with an icon and the
  word, only the released, monitored books without a file stay, and a line says "N of M books". The same
  with **By series** (a series heading with no matching book is left out) and with **Covers**. A filter that
  matches nothing says "No missing books" with **Show all**; with the server stopped and the page showing
  saved data it says the books may be out of date instead. Leave the author and come back: the filter is
  still there until the app is closed. Themes: [ ], [ ], [ ]. TalkBack reads each chip with its count and
  whether it is selected: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Book page.** Open a book. Expect the release date, rating, pages, genres, series, the editions and
  each file with its quality, whether the cutoff is met, size and date. Themes: [ ], [ ], [ ]. TalkBack:
  [ ]. 200%: [ ].
- [ ] **Books below the cutoff (#780).** Open a book with a file below the quality cutoff: under the state
  line an orange line with an upgrade icon says "1 file below the quality cutoff" (a count for more),
  with **Search for upgrades**, which sends one book search and says it was accepted; the green
  Downloaded stays. A book whose files all reach the cutoff shows no line; while the files load, or when
  they cannot be read, there is no line either. At 320 dp and at 200% and 300% text the line wraps.
  Themes: [ ], [ ], [ ]. TalkBack: [ ] (the line is one item with the count, the button reads "Search
  for upgrades, Author - Book"). 200%: [ ].
- [ ] **Series of a book.** Open a book that belongs to a series of several books, with some of them in the
  library and some not, then a book of no series. Expect a **Series** section with the series name and
  **Book N of M**, a strip of portrait covers in series order, each with its place, title and state as an
  icon, a word and a colour (Downloaded green, Missing red, Downloading purple), the open book marked
  **This book** and in its place; a tap on any other book opens it, a book the phone has not saved
  (open a book from the Calendar before its author) shows its place and **State not read** and still opens,
  and a book of no series shows no section. A
  series of more than 40 books shows 39 and the open book, with how many more there are. Switch the
  network off and pull to refresh: the strip stays with its age and **Retry**. With artwork switched off
  the covers show the position number. Themes: [ ], [ ], [ ]. TalkBack reads place, title and state as one
  button: [ ]. 200%: [ ]. 300%: [ ].

### Actions

- [ ] **Monitoring.** From the author and the book page switch monitoring off and on. Expect only that to
  change. Themes: [ ], [ ], [ ]. TalkBack: [ ].
- [ ] **Search and interactive search.** Search automatically for an author and a book, then open
  **Interactive search**: each release with its indexer, size, quality, seeders and its rejections; grab
  one that is refused and expect the app to say so before it sends. TalkBack: [ ]. 200%: [ ].
- [ ] **Search and add.** Search for an author, then a book. If the server's metadata source is down,
  expect the message that says it may be the cause. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Add a book.** Add the book of an author you do not have with **Only this book**. Expect the author
  added with that one book monitored. TalkBack: [ ].
- [ ] **Search for it now.** The same with **Search for it now** on. Expect one search for that book.
- [ ] **Edit author.** Change the quality profile, metadata profile, **Monitor new books** and tags. A new
  metadata profile asks first. No path field. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **No change while Readarr refreshes the author (#599).** Start a refresh of an author and, while it is queued or running, switch the author
  off, edit the author and edit a selection that includes it. Expect each to send nothing and to say that Readarr is refreshing, and the selection
  to be refused whole. Book monitoring is not refused. After the refresh has ended the same changes are sent. Themes: [ ], [ ], [ ]. TalkBack: [ ].
  200%: [ ].
- [ ] **Delete.** Delete an author and a book you can lose. Expect the folder, the number of files and their
  size named, Delete files off at first, and the exclusion off. TalkBack: [ ]. 200%: [ ].
- [ ] **Selection.** Select several authors; set monitoring, profile, tags; **Rename files**; delete; search.
  Expect Rename files to say why it sends nothing while the server's **Rename books** is off. Themes:
  [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Server commands.** Update all, RSS sync and Search all missing: each asks first, shows its progress
  and its outcome. TalkBack: [ ].
- [ ] **Unmatched files.** Open it from the Readarr page. Match a file to a book (it stays where it is),
  delete one file, and run **Add missing authors**. TalkBack: [ ]. 200%: [ ].
- [ ] **Change quality.** On a book file. Expect the question, the file named, and nothing changed on disk.
  TalkBack: [ ].
- [ ] **Change edition.** Pick another edition. Expect what happens to the files named for the server you
  have (Readarr keeps them on the edition they were imported as, Bookshelf puts them on the new one).
  TalkBack: [ ].
- [ ] **Preview rename.** Turn **Rename books** on in the server, open the preview for an author and for a
  book, untick one file and run it. Expect no path typed, the list read again before it is sent, and the
  progress. With the setting off expect that nothing is offered. TalkBack: [ ]. 200%: [ ].
- [ ] **Preview retag.** The same for retag; expect the warning that files are rewritten, and, with tag
  scrubbing on, that other tags are erased. A file in a Calibre library cannot be ticked. TalkBack: [ ].
  200%: [ ].
- [ ] **Delete a book file.** On a file you can lose. Expect the file named and the other files kept.

### Activity, Wanted, calendar

- [ ] **Queue.** Expect each entry with the author and book, the cover where there is one, progress, status
  and a stalled entry marked Needs attention. A download the server could not match keeps its release name
  and offers the manual import. Remove one entry with and without the block. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Manual import.** Import a file into a book that already has files. Expect the warning that the
  server deletes every file the book has, in any format, and the edition chosen. TalkBack: [ ]. 200%: [ ].
- [ ] **History and blocklist.** Filter by event and quality; **Mark as failed** on a grabbed event; the
  blocklist by protocol and removing an entry. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Wanted.** Missing and Cutoff unmet, each sort key, monitored and unmonitored, and **Monitor
  selected**. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Calendar.** The month and week, with **Show unmonitored**. Themes: [ ], [ ], [ ]. TalkBack: [ ].
  200%: [ ].
- [ ] **Home and health.** No longer applies (discovery-first slices 5 and 6): Home has no Needs attention and no Coming up; a book not out yet is in Coming soon on the Tonight feed. Was: Needs attention on a server problem; Coming up with a book that is not out yet.
- [ ] **Notifications.** Grab and import of a book; the notification names the author and book. Notifications
  need a physical phone.

### Statistics, status, import lists

- [ ] **Statistics.** The totals, books on disk against missing, **Most missing** (the ten authors with the
  most missing books, each with the Missing icon and "N books missing", a row opening the author, the
  figures adding up to the missing total), authors by quality profile, the largest authors, by tag; each
  figure opens the filtered library; each chart as a table. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Status.** Version, health, disk space, root folders, scheduled tasks, updates and events; read only.
  TalkBack: [ ]. 200%: [ ].
- [ ] **Import lists.** Each list with its source, what it monitors, its profiles and folder; read only.
  TalkBack: [ ].

## Prowlarr against real servers

Verdict of round 1: **no crash, no data lost and no defect of the app on Prowlarr 3.1.0.5799 and 1.17.2.4511; one defect found in the version limit, fixed here.** On Prowlarr before 1.17 a grab that failed
answered 200 and a download client chosen by the app was ignored ([#539](https://github.com/arr-client/arr-client/issues/539)), so the app would have
reported a grab as accepted that Prowlarr had not made, and would have sent a download to a client the person did not choose.
The module's minimum is raised from 1.0 to **1.17.2.4511**, the earliest version seen to answer correctly. Prowlarr is **partly verified**: this
round ran the app's adapters, not a screen and not a device, and the "Not run" list below is long.

Date: 2026-12-09, from about 21:15 to 22:00 UTC (the container clock). **How it was run**: no emulator and no APK. The app's own code ran in
throwaway Dart tests (not committed): the app's real HTTP client (`InstanceHttpClient`, the `X-Api-Key` header) behind the module's allow-list
client, into the real `ProwlarrModule.probe`, `ProwlarrIndexerSearchAdapter` (`indexers`, `categories`, `search`, `grab`, `grabMany`,
`indexerStatistics`), `ProwlarrHistory`, `ProwlarrSetup`, `ProwlarrSystemAdapter` and the module's health provider. No request left the module's
allow-list. Code under test: main at **d9c0e326** for the first runs on 3.1.0.5799 and 1.0.1.2220 (connect, reads, search, grabs, client down),
and at **db2776c9** (the indexers board of #538 merged) for the rest. Behaviours seen by the app's adapters are called "the app" below; the
version bisection of the grab answers was done by plain requests, as the table says.

Servers, all throwaway containers of `lscr.io/linuxserver/prowlarr`:

- **3.1.0.5799** (`3.1.0.5799-ls170`), the tested version, with an application list that was empty (no Sonarr or Radarr was set up to sync
  to).
- **1.17.2.4511** (`1.17.2.4511-ls69`), the minimum, and for the version limit **1.0.1.2220**, **1.2.2.2699**, **1.11.4.4173**, **1.15.0.4361**,
  **1.19.0.4568**, **1.29.2.4915** and **2.7.0.5723**. No image of 1.0.0 to 1.0.0.x or between 1.15.0.4361 and 1.17.2.4511 was run.
- Four fake Torznab indexers made for this round (Python, on the host): one that answers 7 releases (a TV show, a film, an album, a book, and
  two with a download link that fails with 500 and 404) and 150 releases for one query, one that answers nothing, one that answers 503 to a search,
  and one that was turned off. They carry no real tracker and no real files.
- Download clients: three **stub** qBittorrent servers made for this round (accept, answer "Fails.", answer 500), and one real **qBittorrent
  5.3.1** (`5.3.1_v2.1.3-ls490`) with made-up one-kilobyte torrent files whose tracker does not resolve, used only for two accepted grabs and for the
  duplicate. No download was started and no data was moved. Prowlarr's priorities were set by hand so that "Prowlarr's own choice" was the accepting stub.
- The indexers, clients and one tag were added to the servers through Prowlarr's own API, not through the app, which cannot do it. Prowlarr
  settings were not changed by the app.

Containers, volumes, the stubs and the scratch files were removed afterwards.

### Results

"3.1" is Prowlarr 3.1.0.5799 and "1.17" is 1.17.2.4511. Each result was read back from the server's answer or from the stub's log of calls.

| Area | Check | Versions | Result |
|---|---|---|---|
| Connect | `probe`: the version it reports equals `system/status` | 3.1, 1.17 | Pass: 3.1.0.5799 and 1.17.2.4511 accepted, not newer than tested |
| Connect | A wrong API key; a closed port; a wrong sub-path (`/prowlarr`) | 3.1, 1.17 | Pass: `AuthFailed`, `Unreachable`, and `ProxyInterception` for the sub-path (Prowlarr answers any path with its HTML page) |
| Connect | 1.0.1.2220 with the new minimum | 1.0.1.2220 | Pass: `UnsupportedVersion` carrying 1.0.1.2220 |
| Indexers | The list with the state of each: one turned off, one backed off after failures, two on. The backed-off one showed its "until" and "last failure" times; `supportsPagination` was true on 3.1 and 1.17 and false on 1.0.1.2220 | 3.1, 1.17 | Pass |
| Indexers | A grab whose indexer link failed put that indexer into a back-off of about a minute, after which a search of all indexers answered nothing at all until the back-off passed | 3.1, 1.17 | Seen. The app shows "No results"; the Indexers tab shows the pause |
| Health | `health`: none at first; after the failed searches and grabs one `IndexerStatusCheck` warning (two issues on 1.17) | 3.1, 1.17 | Pass |
| Categories, applications, download clients, tags | 76 categories on 3.1; no application; four download clients with protocol, on and priority (the app reads no setting of them); one tag | 3.1, 1.17 | Pass. The application list and its health problems were empty, so a row with a problem was not seen |
| System | Status, 0 commands, 8 to 9 scheduled tasks, 5 updates, the log (pages and the `warn` level) | 3.1, 1.17 | Pass. Prowlarr itself writes `apikey=(removed)` into its log lines |
| Search | A text search of "alpha": 4 releases with indexer, protocol, size, age and seeders equal to the raw record | 3.1, 1.17 | Pass |
| Search | The kinds: TV, Movie, Audio and Book each answered the releases the fake indexer holds for that term | 3.1, 1.17 | Pass |
| Search | Choosing one indexer; choosing categories | 3.1, 1.17 | Pass for the indexer. The fake indexer ignores categories, so a category filter was sent but **not shown to narrow** anything |
| Search | An indexer that answers nothing | 3.1, 1.17 | Pass: an empty list. Slow: this took over 30 seconds on 3.1 |
| Search | Only an indexer that fails (503), or only the one that is turned off, selected | 3.1, 1.17 | Pass: `Validation` "Search failed due to all selected indexers being unavailable". With every indexer selected, the failing one is left out without a word |
| Search | A term that matches nothing; a blank term | 3.1, 1.17 | Pass: empty list; blank is refused before any request |
| Search | A search sent **without** `limit` | 1.0.1.2220, 1.17, 1.29.2 | Answers an empty list. The app always sends `limit=100`; 3.1 and 2.7 answer without it |
| Paging | A query with 150 releases: `limit=100&offset=0` gave 100 (first to last in order), `offset=100` gave the other 50, `offset=200` gave 0 | 3.1, 1.17 | Pass. With one indexer selected the same |
| Grab | Prowlarr's own client choice (no `downloadClientId`): accepted, the accepting stub counted one add | 3.1, 1.17 | Pass |
| Grab | A chosen client (the accepting stub): accepted, one add | 3.1, 1.17 | Pass |
| Grab | The real qBittorrent chosen: accepted; the same result again: **409** "Download client rejected release: QBittorrent rejected the torrent file due to a conflict", shown as "The download client rejected it: ..." | 3.1 | Pass. The duplicate is qBittorrent's conflict answer |
| Grab | A client that answers "Fails." (stub) | 3.1, 1.17 | **500** "Download client failed to add torrent": `ServerError`, one add call |
| Grab | A client that answers 500 (stub) and a client that is stopped | 3.1, 1.17 | **500** "Failed to connect to qBittorrent, check your settings." and "..., please check your settings.": `ServerError`, one call |
| Grab | An indexer link that fails with 500, and with 404 | 3.1, 1.17 | **409** "Getting release from indexer failed": worded "Prowlarr could not get the download from the indexer, so nothing was sent to a download client."; the stubs saw no call |
| Grab | No download client at all (all deleted) | 3.1 | **500** "Torrent Download client isn't configured yet": `ServerError` carrying the message |
| Grab | A result Prowlarr no longer holds (an unknown guid) | 3.1, 1.17 | **404** "Couldn't find requested release in cache, try searching again": `NotFound` |
| Grab | A client id that does not exist | 3.1, 1.17 | **500** "Sequence contains no matching element": `ServerError`. The app only offers ids it read |
| Grab | A grab is sent once: every refused grab above made one POST and the stubs counted one add call each; nothing was retried | 3.1, 1.17 | Pass |
| Bulk | Two good results: both reported; a good one and one with a failing link: only the good one reported, the other left out without a reason (the app says "not reported"); an empty list refused before any request | 3.1, 1.17 | Pass. The accepting stub counted five adds for the five results accepted in the round (one single, one with a chosen client, two in the first bulk, one in the second) |
| Statistics | `indexerstats` for a window of two days: queries, grabs, failed queries and failed grabs for each indexer, its grabs equal the grabbed events of the history (15 on 3.1, 10 on 1.17, of which 8 and 5 failed); the indexer turned off from the start had none on 3.1 | 3.1, 1.17 | Pass |
| History | The first page of 50 (75 and 102 events), grabbed only (10 and 15), queries, failures only (8 and 14), one indexer, page 2; the client name of a grab is read on 3.1 and empty on 1.17 | 3.1, 1.17 | Pass. A failed grab shows as a failed event |
| Secrets | The app's diagnostic log after four failed grabs and a wrong-key read held the status of each and no key, no host name and no address | 1.17 | Pass |
| Version limit | A grab of a failing link, an expired result, a refusing client and a missing client, with and without a chosen client, by plain requests | 1.0.1.2220, 1.2.2.2699, 1.11.4.4173, 1.15.0.4361, 1.17.2.4511, 1.19.0.4568, 1.29.2.4915, 2.7.0.5723 | **Defect before 1.17**: 1.0.1.2220 and 1.2.2.2699 answered **200** to every one, with nothing sent for a failing link or an expired result; 1.11.4.4173 and 1.15.0.4361 answered 409 and 404 correctly but **ignored the chosen client** (200, sent to the client by priority); 1.17.2.4511 and later answer correctly. Fixed here by the minimum ([#539](https://github.com/arr-client/arr-client/issues/539)) |

Defects of this round, ranked (data loss, wrong data, crash, missing feature, cosmetic): **one, fixed here.** Prowlarr before 1.17 misreported a
grab and ignored the chosen client; with the app's minimum at 1.0 that would have shown a grab as accepted that was not made. Behaviours of the
servers that the release notes say:

1. **A failed grab backs the indexer off**: for about a minute a search of all indexers answers nothing.
2. **A search with every indexer chosen leaves a failing indexer out without a word**; one chosen alone is refused as unavailable.
3. **A grab with a chosen client that is down, refuses or is not configured is a 500**, and the app does not say which; it says what may be at
   fault.

### Not run in round 1

- **Every screen, the release build and any device**: this round ran adapters, not widgets. Nothing was looked at: not the Prowlarr page and its
  (the Home tile no longer applies, discovery-first slice 6), the Indexers board, the Search, History, Statistics and Setup screens, the grab confirmations, the batch bar, nothing at 200% or 300% text,
  in the dark theme or with TalkBack.
- **An application that syncs**: no Sonarr, Radarr, Lidarr or Readarr was set up in Prowlarr, so the Applications list was empty and a row with a
  health problem or a tag was not read.
- **Versions**: Prowlarr 1.0.0, 1.16.x to 1.17.1, 2.0 to 2.6 and 2.7.1 and later, 3.0 and 3.1.1 and later (none exist as images here, or none was run); and Usenet
  (SABnzbd, NZBGet) clients and indexers.
- **Real services**: a real indexer, a real tracker, a real download, a private tracker with a grab limit.
- **Search**: a category filter that narrows (the fake indexer ignores categories); a search by an id; indexer flags such as Freeleech; an indexer
  that answers 429 or a rate limit; a search that takes the full two minutes.
- **Connect and failures**: HTTPS, a self-signed or changed certificate, basic authentication, a reverse proxy, a slow or cut answer, a restart, a locked
  database.
- **Notifications and the background checks**: the notification engine was not run; only the health read that feeds it.
- **Kept data**: the saved list of the Indexers board (schema 6) was tested only by the unit tests; the upgrade from v0.6.0-beta.1 was not run on a device.
- **Scale and platform**: hundreds of indexers, other time zones, a physical phone, other Android versions, the arm64 APK.
- **What the app does not offer**: any setting of Prowlarr, turning an indexer on or off, testing one and syncing applications is done on the
  server, and was done by hand for this round.

What only a person or a device can check (a physical phone, TalkBack, real indexers, the release-key update path) is, as for the other services, not
claimed by anything in this section ([the list](#sonarr-what-is-left-for-the-owner)).

## Prowlarr contract fixtures

The recordings of Prowlarr 3.1.0.5799 existed already (`packages/modules/prowlarr/test/fixtures/3.1.0.5799`). In this round seven recordings of
a refused grab were made again from the container, on 2026-12-09 (UTC), sanitised with `tool/sanitize_fixture.dart`, with the server's own message:
`grab_client_rejected` (409, a duplicate in qBittorrent), `grab_indexer_failed` (409), `grab_client_refused` (500, a client that answers "Fails."),
`grab_client_unreachable` (500, a client that is stopped), `grab_no_client` (500), `grab_expired` (404) and `grab_client_missing` (500). Only
those fixed server messages were added to the closed `message` list of `tool/fixture_allow_list.dart`; the `description` of each (a stack trace) stays
redacted. `packages/modules/prowlarr/test/contract/grab_wire_test.dart` sends them through the app's real network client and no longer holds wording
taken from source. The other recordings of the round (search with 100 results, history and statistics windows) were not added; those already in the
repository stay.

Not recorded and not claimed: a grab on 1.17.2.4511 or any other version, a Usenet grab, the answer of an application that has a health problem, and
every screen, emulator or phone.

## Prowlarr screens: device checklist

**Nobody has run this list.** Every box is unchecked and no result is recorded. The Prowlarr screens were tested at widget level over recorded
fixtures and with fakes. No screen of Prowlarr was opened on an emulator in the round above. What Prowlarr offers and what is missing is in
[prowlarr-parity.md](product/prowlarr-parity.md).

How to run it: a release build of the commit that is tagged, a Prowlarr 3.1.0.5799 (and one of 1.17.2.4511 for the refusal in the last steps) with
several indexers of mixed state (one turned on and answering, one turned on that fails, one turned off, one private and one public if you have them),
an application or two that Prowlarr syncs to (one with a tag), at least two download clients of the protocol you grab, with one that you can stop, and a
tag. Grab only to a client and an indexer you can lose a download on. The words for **Light, dark and true black**, **TalkBack** and **200%** are those of
the Sonarr checklist above; **300%** is the largest text setting of the phone, with every label whole and nothing cut or overlapped. State must always be a
word and an icon as well as a colour. Write the date, device, Android version, server version and the commit beside a box when you tick it; leave the
box empty if you did not run the step.

Do not read a box here as a result. A step that fails is a new issue, not an edit of this list. Run every step that grabs on a client you can lose a
download on.

### Prowlarr: what is left to run

All 32 steps below are unchecked. The order that covers the most with the fewest steps is:

1. **Prowlarr page and tile**, **Indexers board**, **Summary, sort and find**.
2. **Search**, **Kinds and filters**, **Result facts**, **Filter the found results**, **Seeder badges**, **Kind tiles and chips**, **Next 100**, **Empty and failing**.
3. **Grab one**, **Grab with a chosen client**, **Refused grabs**, **Grab again**, **Grab several**, **An expired result**.
4. **Statistics**, **History**, **History by day**, **Setup**, **Status**.
5. **A server that is down**, **An old Prowlarr**, **Update over v0.6.0-beta.1**, **Notifications**.
6. **TalkBack** and **300%** on every step that names them, once, on the phone.

The steps that only a real server can answer are **Grab one** to **An expired result**, **Refused grabs**, **Next 100**, **History**, **Statistics**,
**A server that is down** and **An old Prowlarr**.

### Prowlarr page and indexers

- [ ] **Prowlarr tile on Home.** No longer applies (discovery-first slice 6): Home has no tiles and shows no counts; the counts are on the page. Was: expect the counts of indexers turned on, paused and turned off, in words, an icon and a colour each, and health.
  Nothing is sent when Home opens beyond reads. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Prowlarr page.** The same counts, **The last 24 hours** (queries and grabs), health messages and the shortcuts to Indexer search and
  Statistics, and Status. A part that fails says so and offers **Retry**. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Indexers board.** Each indexer as a coloured row (green turned on, orange paused after failures with the time, grey turned off), each state
  an icon and a word, with Torrent or Usenet, Public, Semi-private or Private, priority, what it serves and tags. No address, key or setting is
  shown. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Summary, sort and find.** Tap All, Turned on, Paused and Turned off; sort by Name, Priority and State; type part of a name with a capital
  or an accent. The sort and state are kept after leaving; the typed name is not. TalkBack: [ ]. 200%: [ ].
- [ ] **An indexer's figures and Search this indexer.** Each row shows **Last 30 days** with Queries, Grabs, Failed and Average response; an
  indexer with failures or a slow average shows it in the warning colour with the word; one that was not asked says **No activity in this
  period**. With Prowlarr's statistics failing, the rows still list under one warning with **Read the figures again**. **Search this indexer**
  opens Search with only that indexer in Filters and sends nothing until Search is pressed. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **A paused indexer.** Make an indexer fail (stop its address), search, and reopen the board: it reads Paused with a time, not Turned on.
  After the time it reads Turned on again. TalkBack: [ ].
- [ ] **The list when Prowlarr cannot be read.** Stop Prowlarr, open the Indexers tab: the last list shows with how old it is and why. TalkBack: [ ].

### Search

- [ ] **Search.** Type a term and search. Expect nothing to be sent until you press search, the count, and each result with its indexer, size, age and
  peers. A blank term is refused. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Kinds and filters.** Open **Filters**: choose Text, Movie, TV, Audio and Book, indexers and categories. Changing them does not search; the
  notice says the results are from the earlier search and **Search again** repeats it. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Result facts.** Categories, number of files, how often grabbed, the day published and flags (Freeleech) where the indexer sent them; a fact it
  did not send is left out. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Filter the found results.** The words box and the protocol chips; the count says how many are shown; nothing is requested. TalkBack: [ ].
- [ ] **Seeder badges and Hide dead (#726).** Search a torrent indexer that sends seeders: each torrent row is tinted and edged and says No seeders (0, red, error icon), Few seeders (1 to 4, orange, warning icon) or Well seeded (5 and over, green, check icon) above its title; a Usenet result has no badge. The bands are written once, in a sentence behind the button **What the seeder badges mean** above the list: closed to start with, open after a tap, and TalkBack says whether it is open and reads the sentence. At 300% the first result is not pushed down by the sentence. **Hide dead** hides the No seeders results and says how many; nothing is requested. Grab a No seeders result: the confirmation adds "Nobody is seeding this result. Prowlarr will accept it but the download may never start." and the grab still goes through; a batch holding one says so. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the row starts with the kind, then the swarm word). 200%: [ ]. 300%: [ ] (the badge wraps).
- [ ] **Kind tiles and chips (#798).** Search a term that several indexers answer with movies, TV, music and books together. Expect each result to start with an outlined tile with an icon and a word (Movies, TV, Audio, Books or Other), grey like the page and never red, purple, green or orange, and a result with no category to have no tile. Above the list expect **All kinds** and one chip per kind found, each with its count ("Movies 12"), and a line saying the counts are of the results found and the indexers are not asked; nothing is requested when you tap a chip. Choose **Books**: only books stay, and "N of M results shown" says how many. Add **Torrent**, **Hide dead** and a word: they combine. Choose a kind and a word that match nothing: the page says which kind and **Show all results** brings everything back. In select mode tick a result, choose another kind: a line says how many selected results are hidden and the grab holds only the shown ones. Themes: [ ], [ ], [ ]. TalkBack reads the kind once at the start of a row, and each chip with its count and whether it is chosen: [ ]. 200%: [ ]. 300%: [ ] (the chips wrap and no word is cut).
- [ ] **Next 100.** Search for something an indexer answers with 100 or more results. Expect the notice that the list may be cut off and **Show the
  next 100** once per press; where the indexer cannot send more, no button. TalkBack: [ ]. 200%: [ ].
- [ ] **Empty and failing.** A term nothing matches ("No results", with the note that a failing indexer is left out); choose only the indexer that
  fails or is turned off and expect the refusal that it may be unavailable. TalkBack: [ ].

### Grabs

- [ ] **Grab one.** Press Grab. Expect the confirmation naming the result and its indexer and that it is sent once, the list of download clients
  with Prowlarr's own choice first, and the answer worded as accepted by Prowlarr and not as a download started. Check in the download client that it
  arrived. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Grab with a chosen client.** Choose another client than the default. Expect the answer to name it, and the download in that client. A client of
  another protocol or one turned off is not offered. TalkBack: [ ].
- [ ] **Refused grabs.** Grab (a) a result the client already holds, (b) with the download client stopped, (c) a result whose indexer link fails.
  Expect (a) "The download client rejected it" with its reason, (b) that Prowlarr failed to hand it over and the client may be unreachable,
  (c) that Prowlarr could not get the download so nothing was sent. None says "try another" and each sends once. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Grab again.** After an outcome the app could not tell (cut the connection while it sends), the confirmation asks **Grab this result again?**
  and says to check the download client first. A result sent or accepted cannot be grabbed twice. TalkBack: [ ].
- [ ] **Grab several.** **Select results to grab several**: at most 10, **Select all shown**, **Select none**; the bar with the count; the confirmation
  with the titles; the answer listing Accepted, Not reported, Outcome unknown and Not sent. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **An expired result.** Leave the results for a long while (Prowlarr keeps them a short time) and grab one: expect "search again". A result being
  replaced cannot be grabbed. TalkBack: [ ].

### Statistics, history, setup, status

- [ ] **Statistics.** 7, 30 and 90 days; the totals, the indexers worth a look (Failing often, Slow, each with colour, icon and words), the charts, and
  **Show as table**. Tap a figure to open the Indexers tab for that indexer. With no figures the screen says so. **Queries and grabs by app** (#727): each app
  by name without its version, queries and grabs in words, the ten biggest in the chart and all in the table; with no app the screen says "No app asked in this
  period"; no host or address shows. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **History.** Newest first; the kind chips, **Failures only**, **Indexers**, **Show older**; a row's kind, indexer, query, release, results,
  client, time and Succeeded or Failed in words. **History of this indexer** from an indexer. **Asked by** the app, the kind of search and **Took** the time
  (#727); a time of 2 seconds or more says **Slow** with a warning icon; the **Asked by** chips filter the loaded rows and say "N of M loaded". Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **History by day (#732).** A heading for each day, **Today** and **Yesterday** with the date (or the date alone with relative dates off), above rows that
  show the time only. The heading says how many events of that day are loaded ("14 events loaded so far" while **Show older** is there, "14 events" when
  every event is loaded) and, where some failed, "2 failed" with an icon. Tap **Show older**: the counts grow and no heading repeats at the seam. Choose a
  kind, **Failures only** or an **Asked by** app: the counts follow the rows left. Swipe by headings with TalkBack: each heading is read whole, with its
  counts, and is not a button; a row is read with the full date. Near midnight: an event just after and one just before sit under different headings.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Setup.** Applications (kind, sync level, on, tags, a problem in orange or red), Download clients (protocol, on, priority) and Tags (what uses
  each). No key, password or address shows. A section that fails offers a retry and the rest stays. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Status.** From the Prowlarr page: version, database, health, scheduled tasks, updates and events with a level filter. No root folders and no disk
  space. Log lines with a key or an address show [redacted]. TalkBack: [ ]. 200%: [ ].

### Connection, upgrade, notifications

- [ ] **A server that is down.** Stop Prowlarr: the page and each tab keep the last data with its age and offer **Retry**; the app does not
  freeze. Start it and expect it to read again by itself. TalkBack: [ ].
- [ ] **An old Prowlarr.** Add a Prowlarr older than 1.17.2.4511 (for example 1.15): expect the test to refuse it as too old, with its version, and
  no search or grab offered. TalkBack: [ ].
- [ ] **A wrong key and a wrong address.** The messages for a rejected key, a closed port and a sub-path with no Prowlarr. TalkBack: [ ].
- [ ] **Update over v0.6.0-beta.1.** Install this build over v0.6.0-beta.1 with your services in it: they, their sign-ins and accepted certificates are
  kept. The local database moves to schema 6, so a **downgrade** to an older build cannot open it; do not try it on data you need.
- [ ] **Notifications.** A Prowlarr health problem (an indexer that fails) notifies once. Notifications need a physical phone.
- [ ] **Light, dark and true black, and 300%.** The Search, Indexers, History and Setup tabs and the Prowlarr page in each theme and at the largest text
  size: nothing cut, overlapped or unreadable. TalkBack reads every control's name and state. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 300%: [ ].
  Widget tests (#661) already check Search, its filter sheet, the Indexers tab and one indexer's page at 320 dp and 300% in the three themes; History and Setup are not covered by them.

## Local network permission: device checklist (#164, #27)

**Nobody has run this list.** The asking and the wording were tested at Dart level with the platform
channel faked; no phone with Android 17 or later was available. Every box is unchecked. Write the
date, device, Android version and commit beside a box when you tick it.

- [ ] **Asked when the app opens (#164).** On Android 17 or later, import a setup with a Sonarr at a
  private address (for example `http://192.168.x.x:8989`) on a phone that has not been given the
  permission, then open the app on Wi-Fi without testing anything. Expect: the dialog **Allow local
  network access** appears once, **Continue** shows Android's own question, and after **Allow** the
  service connects. **Cancel** does not show Android's question and the dialog does not return until the
  app is started again. Light, dark and true black: [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Asked when a service appears.** With the app open and the permission not given, add a
  service at a private address (or import one). Expect: the same dialog, once.
- [ ] **Denied twice, then settings (#164).** On Android 17 or later, answer Android's question with
  **Don't allow** (twice if it asks again), then reopen the app. Expect: after **Continue** the dialog
  **Local network access is off** appears; **Open settings** opens this app's page in Android's settings
  and the permission can be allowed there; **Not now** closes it. Record whether Android showed its own
  question at all on the second and later tries (the app does not assume it does). Light, dark and true
  black: [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Allowed in settings, back in the app.** After allowing in the settings, return to the app and
  open a local service. Expect: it connects with no further dialog.
- [ ] **Not asked when not needed.** With the permission given, or with only public addresses saved,
  open the app. Expect: no dialog.
- [ ] **Hotspot (#27).** Turn on the phone's own Wi-Fi hotspot, join it with a laptop or another
  phone that runs a service, and add it by its address on the hotspot subnet (usually
  `192.168.43.x` or `10.x.x.x`). Record: does Android show the permission question, is the service
  reachable with the permission denied and with it allowed. Expect if the connection fails: the test
  says **No answer** and the paragraph about the hotspot or USB tether.
- [ ] **USB tether (#27).** As above with USB tethering and the service on the computer.
- [ ] **Record what `ConnectivityManager` reports.** During both hotspot and tether runs, note
  whether the network that carries the server is listed with the Wi-Fi or Ethernet transport. If the
  permission is required there and the app does not ask, treat the tethered interface's subnet as
  local in `LocalNetworkPlugin.snapshot()` (the one change that would close #27).
- [ ] **Wi-Fi off, address local.** Turn Wi-Fi off, keep mobile data, test a service at a private
  address. Expect: **No answer** with the paragraph about the hotspot or USB tether.

## Bazarr against real servers

Verdict of round 1: **no crash, no data lost and no defect of the app's requests on Bazarr 1.6.2 and 1.5.0, the minimum. Two of the app's
documents were wrong and are corrected here, and one gap was filed ([#569](https://github.com/arr-client/arr-client/issues/569)).** Bazarr is
**partly verified**: this round ran the app's adapters against two real Bazarr servers with a local subtitle provider; it opened no screen, used no
phone and reached **no real subtitle provider**. A subtitle was found, downloaded, replaced, synchronized, blacklisted and deleted, but only from the
track that was inside a made-up video, never from a provider's website.

Date: 2026-12-10, from about 13:45 to 14:30 UTC (the container clock). **How it was run**: no emulator and no APK. The app's own code ran in throwaway
Dart tests (not committed): the app's real HTTP client (`InstanceHttpClient`, the `X-API-KEY` header), into the real `probeBazarr`,
`BazarrSubtitleProvider` (`summary`, `browseSeries`, `browseMovies`, `browseEpisodes`, `wanted`, `history`, `blacklist`, `titleHistory`, `forMedia`,
`autoSearch`, `manualSearch`, `download`, `sync`, `delete`, `addToBlacklist`, `removeFromBlacklist`), `BazarrSystemAdapter` (status, scheduled tasks,
jobs, updates, events, health) and the module's own readers of providers and language profiles, with the Browse and Wanted view functions
(`coverageOf`, `wantedKindOf`) applied to what they returned. The requests did not pass the module's allow-list client, which has its own tests; no
screen, no confirmation dialog and no request mark of a title ran. Code under test: main at **f6785d64**. Setting Bazarr up, the upload of a
subtitle (history action 4), the check of what was on the disk, and the recording of fixtures were plain requests and `docker exec`, not the app.

Servers, all throwaway containers:

- **Bazarr 1.6.2** (`lscr.io/linuxserver/bazarr:v1.6.2-ls374`), the tested version, and **Bazarr 1.5.0** (`docker.io/linuxserver/bazarr:1.5.0`,
  package `v1.5.0-ls285`), the minimum. A third, **1.4.5** (`docker.io/linuxserver/bazarr:1.4.5`), only to be refused. No other version was run, and no
  1.5.1 to 1.5.x.
- **Sonarr 4.0.20.3014** and **Radarr 7.0.3.10918** (`7.0.3.10918-ls328`), one of each, linked to both Bazarrs, on one shared media volume.
- Content made for the round, with `ffmpeg` inside the Bazarr container: a series *Pioneer One* with three episodes (two with an English subtitle
  track inside the video, one without), a series *The Simpsons* with 59 episodes in three seasons (all without a subtitle), the films *Night of the
  Living Dead* (an embedded track) and *Metropolis* (none). Each is a 64 by 48 black video with a silent audio track. Bazarr ignored a video with no
  audio track and one of 2 KB, so those were made again.
- **Providers.** The only provider that could work was Bazarr's own `embeddedsubtitles`, which reads the track inside the video; it needs no network.
  "Use embedded subtitles" was turned off so that a video with an English track still counts as missing it. `podnapisi` was turned on as well and could
  not be reached (the containers have no name resolution), which made a throttled provider on 1.5.0. **No real provider was reached and no subtitle
  site was contacted.**
- Language profiles made for the round: *English* (en) and *French and English* (fr; en, hearing impaired). *Pioneer One* and *The Simpsons* have the
  first, *Night of the Living Dead* the second, *Metropolis* none.
- A quirk of the stack, not of the app: Bazarr 1.6.2 wrote `hostname: .inf` into a fresh config, which YAML reads as a number, and refused every
  settings change until the line was edited by hand. 1.5.0 did not.

Containers, volumes, the network and the scratch files were removed afterwards.

### Results

"1.6.2" is Bazarr 1.6.2 and "1.5.0" is Bazarr 1.5.0. **Answer** is how long the app's request took to be answered; **done** is when Bazarr's job
list showed nothing pending (1.6.2) or, on 1.5.0, which has no job list, a wait of 3 seconds that is not a measurement.

| Area | Check | Versions | Result |
|---|---|---|---|
| Connect | `probe`: version, not newer than tested | 1.6.2, 1.5.0 | Pass: 1.6.2 and 1.5.0 accepted |
| Connect | A wrong API key; a closed port; a wrong sub-path (`/bazarr`); Sonarr's port | both | Pass: `AuthFailed`, `Unreachable`, `ProxyInterception` (Bazarr answers any path with its page), and `AuthFailed` for Sonarr (a wrong-service answer was not reached) |
| Connect | Bazarr 1.4.5 with the minimum at 1.5 | 1.4.5 | Pass: `UnsupportedVersion` |
| Home | `summary`: wanted movies and episodes from one-row reads; the versions of Sonarr and Radarr Bazarr reports | both | Pass: 1 movie, 62 episodes on 1.6.2 (60 on 1.5.0, which counted the two tracks inside *Pioneer One* as present); with Sonarr and Radarr stopped, Bazarr reports their versions as `unknown` and the app shows none |
| Browse | Series and movies with their states | both | Pass: *Pioneer One* Missing 3 (1.6.2) or 1 (1.5.0), 3 files; *The Simpsons* Missing 59, 59 files; *Metropolis* No language profile (`hasProfile` false); *Night of the Living Dead* Missing 2 (fr, en hearing impaired); episodes of a series with their missing language |
| Wanted | Totals and paging | both | Pass: 62 episodes (1.6.2) read as a first page of 50 and a second of 12, 60 (1.5.0) as 50 and 10; 1 movie; each row Missing |
| Search | **Automatic** search of one episode with a track Bazarr can extract (`PATCH episodes/subtitles`) | both | Pass: **found, downloaded and written** (`Pioneer One - S01E02.en.srt` appeared). 1.6.2: answer 6 ms, file on disk about 0.8 s later. 1.5.0: answer 448 ms, the work done in the request |
| Search | Automatic search where nothing can be found: an episode with no track, a Simpsons episode, a movie missing French | both | Pass: answered Ok at once (1.6.2: 2 to 4 ms; 1.5.0: 72 to 104 ms) and nothing appeared. **The throwaway has no real provider**, so "nothing found" is not a finding about a provider |
| Search | The answer to a request for a thing Bazarr rejects: a movie it does not hold, a language it does not know (`zz`) | both | **Differs.** 1.5.0: `404` "Movie not found" and `500`, at once. 1.6.2: **`204` as if sent**, and the job then **failed** in Bazarr's queue (`None is not a valid language`). Filed as [#569](https://github.com/arr-client/arr-client/issues/569) |
| Manual search | `providers/episodes` and `providers/movies` | both | Pass: one candidate for an episode with a track (`embeddedsubtitles`, English, score 100, matches `hash`), none for an episode without one; for the movie whose track is not hearing impaired 1.5.0 offered one and 1.6.2 none; 59 to 105 ms |
| Download | One chosen candidate (`POST providers/episodes`) | both | Pass: file written. 1.6.2: answer 3 to 6 ms, done in 0.6 to 0.8 s. 1.5.0: answer 324 to 397 ms |
| Download | The same candidate again, which replaces the file | both | Pass: one file, a second history row. 1.6.2: 4 ms, done in 0.8 s. 1.5.0: 327 ms |
| Download | A candidate whose token Bazarr no longer holds | both | **Differs.** 1.5.0: `500` at once. 1.6.2: `204`, then a failed job (`Subtitle not found in cache (expired or invalid ID)`); nothing was written. See [#569](https://github.com/arr-client/arr-client/issues/569) |
| Sync | `PATCH subtitles?action=sync` of the downloaded file | both | Pass: 1.6.2 answer 4 ms, done in 0.65 s; 1.5.0 answer 177 ms. History row: "synchronization ended with an offset of 0 seconds and a framerate scale factor of 1.00" (a dummy file) |
| Sync, delete | A path Bazarr does not hold | both | `500`, "Subtitles file not found. Path mapping issue?" (sync) and "Subtitles file not found or permission issue." (delete), at once on both |
| Delete | The downloaded file | both | Pass: the file left the disk, a Deleted event; 16 to 18 ms. A second delete of it: `500` as above |
| Blacklist | Add one from a download row | both | Pass: **the file was deleted from the disk**, the entry listed, every download row with the same subtitle id turned Blacklisted (four rows here), a Deleted event added. 1.6.2 answered in 19 ms and finished in 0.65 s, 1.5.0 answered in 91 ms |
| Blacklist | Add the same one again | both | `500` "Subtitles file not found or permission issue."; no second row |
| Blacklist | Add one whose file was removed behind Bazarr | 1.5.0 | **`500`, and the row was written anyway**: the blacklist listed the entry and its rows read Blacklisted, with the file already gone. The app reads the history again after any answer for this reason |
| Blacklist | The same | 1.6.2 | `500`, **nothing written**: the blacklist stayed empty |
| Blacklist | Remove one; remove it again | both | Pass: `204`. The repeat also answered `204` (nothing to remove is not an error); the entry left and the rows read Blacklisted no more |
| History | Events read, with their kinds | both | Pass: Deleted (0), Downloaded (1), Downloaded by hand (2), **Uploaded (4)** and Synchronized (5), each worded by Bazarr's own description; none read as Other. Action 4 came from a subtitle uploaded with a plain request, as the app cannot upload; 3 (upgraded) and 6 (translated) were **not** produced |
| History | A title's own history (the last 10) | both | Pass: only that episode's events |
| Providers | Statuses | both | Pass: `embeddedsubtitles` Good. On 1.5.0 `podnapisi` **Throttled, ConnectionError, "in 9 minutes"**, read as throttled and listed first. On 1.6.2 `podnapisi` never appeared in the list and was never tried (not understood) |
| Profiles | The language profiles | both | Pass: two, with hearing impaired and forced as flags, the cutoff as null |
| System | Status, scheduled tasks (12), updates, events | both | Pass: versions, database and Python; "every 60 minutes", "in 55 minutes"; the updates list (5 on 1.6.2, 6 on 1.5.0, where the installed version is not in Bazarr's list); the log (12 lines on 1.6.2, 6 on 1.5.0), and the warnings and errors filter with Sonarr stopped ("SignalR client for Sonarr connection as been lost") |
| System | Jobs (1.5.0 has none) | both | Pass: 1.6.2 at least 8 jobs with their states (including failed ones); 1.5.0 `system/jobs` answered no jobs, as the app expects |
| Health | `health` | both | Pass: none, also after Sonarr and Radarr were stopped and a health check was asked for (Bazarr reported no problem within the minute waited), so **a row with a health problem was not seen** |
| Secrets | The app's diagnostic log after a wrong-key read and a good one | 1.6.2, 1.5.0 | Pass: one and two entries, holding neither the key, nor the wrong key, nor the address |

Defects of this round, ranked (data loss, wrong data, crash, missing feature, cosmetic): **none in the app's requests.** Two documents were wrong and are
fixed here, and one gap was filed:

1. **Bazarr 1.6.2 does not do the work before it answers.** The wiki, the parity document and the section below said that a search, a download or a
   synchronization is done inside the request and may take minutes. On 1.6.2 every one of them was queued and answered in 2 to 20 ms; the work
   finished within a second. The five-minute limit is still right for 1.5.0 (which does the work inside the request, in 0.1 to 0.5 s here) and as a
   safe limit, but it has not been reached by anything yet. The documents now say what was seen.
2. **A queued job that fails was not shown anywhere in the app**, so on 1.6.2 an accepted request could end as failed without a word
   ([#569](https://github.com/arr-client/arr-client/issues/569), fixed in #571: the Tasks screen lists the last failed and completed jobs). The message "Search request sent to {name}." is true: Bazarr took it.
3. **1.5.0 writes the blacklist row before it deletes the file**, so a refused add (`500`) can leave the entry. The app already reads again after any
   answer; this round saw the row.

### Not run in round 1

- **Every screen, the release build and any device**: this round ran adapters, not widgets. Nothing was looked at: not the Subtitles page and its tabs, the
  Browse and Wanted boards, the title and search screens, the confirmations, the Bazarr service page (its Home tile no longer applies, discovery-first slice 6), the providers and profiles
  screens, nothing at 200% or 300% text, in a dark theme or with TalkBack.
- **A real provider**: no subtitle came from a provider's website. Not run: a search that finds on a real provider, a score that differs from 100, a
  provider's daily limit, a throttle for `TooManyRequests`, an account that fails, an anti-captcha, the wording of a provider's error in a search, and
  the unknown outcome of a search that goes on for minutes.
- **The timings that matter**: whether a search with three or more real providers, a download from a real provider or a sync of a feature-length video
  stays below the limits of 5 and 2 minutes. The figures above are of a local provider and a 2-minute silent video.
- **History actions 3 (upgraded) and 6 (translated)**, and Extracted (7). Upgrading needs a better candidate; translating sends the text to an outside
  service and was not tried.
- **A health problem** in Bazarr's own list, and a throttled provider on 1.6.2.
- **Connect and failures**: HTTPS, a self-signed or changed certificate, basic authentication, a reverse proxy with a sub-path set in Bazarr, a slow or
  cut answer (an answer lost after the work), a restart during a write, a locked database.
- **Versions**: 1.0 to 1.4.4, 1.5.1 onward and anything after 1.6.2. 1.4.5 was only refused.
- **Scale**: hundreds of titles, a wanted list of thousands, and a log of megabytes.
- **Notifications**: Bazarr gives none.
- **What the app does not offer**: Bazarr's settings, providers' accounts, language profiles, translating and extracting, which were done
  by hand or not at all.

What only a person or a device can check (a physical phone, TalkBack, real providers, the release-key update path) is, as for the other services, not
claimed by anything in this section ([the list](#sonarr-what-is-left-for-the-owner)).

## Bazarr upload against real servers (#553)

Date: 2026-12-10, two throwaway containers (`lscr.io/linuxserver/bazarr:v1.6.2-ls374` and `docker.io/linuxserver/bazarr:1.5.0`), each with one episode and
one film in its database, a 3-second black video for each, a profile of English and French, and English, French and Dutch turned on. No Sonarr, no Radarr, no
provider, no phone and no screen: the requests were made with `curl` in the shape the app sends (multipart form, `forced` and `hi` in lower case), so this
checks what Bazarr does with them, not the app. The adapters and the screens are tested against fixtures recorded here. Containers, volumes and the
scratch files were removed afterwards.

| Check | 1.6.2 | 1.5.0 |
|---|---|---|
| Upload `.srt`, language `nl`, no flags (episode and film) | `204` in 8 to 82 ms, job `Uploading ...` completed in about a second, file `name.nl.srt` | `204` in 83 to 101 ms, file `name.nl.srt` |
| Upload for `en`, which has a file | `204`, the file `name.en.srt` took the new text (replaced) | the same |
| `fr` with forced and hearing impaired | `204`, file `name.fr.forced.srt` (forced wins) | the same |
| `.exe` | `500` `{"message": "Internal Server Error"}` | the same |
| `.srt` of random bytes | `204`, saved as `name.en.hi.srt` with the bytes | `204`, **nothing saved** |
| Language `zz` and an empty language | `204`, then the job **failed** (`None is not a valid language`) | `500` `{"message": "Internal Server Error"}` |
| `UPPER.SRT` | `204`, saved | `204`, saved |
| `forced=True` (capital) | `204`, read as false | `204`, read as false |
| Unknown episode, unknown film | `404` `"Episode not found"`, `"Movie not found"` | the same |
| Video moved away | `500` `"Episode file not found. Path mapping issue?"` | the same |
| Folder made read-only, a new language | `204`, nothing saved, **no `409`** | `204`, nothing saved, **no `409`** |

A first run on 1.6.2 failed every job after saving the file because the profile written for the round lacked a field Bazarr reads; that was the throwaway's
profile, not Bazarr, and the round was run again with a complete profile. Not run: a real provider, a real Sonarr or Radarr, a `409`, `forced` and `hi` set
to anything but the two words, files above 10 MB, a file name with non-ASCII letters, and any version but these two.

Recordings (sanitised with `tool/sanitize_fixture.dart`, the texts added to the closed list of `tool/fixture_allow_list.dart`): `system_languages` on both
versions, `upload_no_video` on both, `upload_server_error` on 1.5.0.

## Bazarr contract fixtures

New recordings, made from the containers above on 2026-12-10 (UTC), sanitised with `tool/sanitize_fixture.dart`, never written by hand:

- **Bazarr 1.5.0** (`packages/modules/bazarr/test/fixtures/1.5.0`): `providers` (one throttled for `ConnectionError`), `profiles`, `system_health`,
  `episodes_blacklist` and `movies_blacklist`, `episodes_history_actions` (actions 0, 1, 2, 4 and 5), and the refusals `blacklist_add_failed`,
  `delete_failed`, `sync_failed`, `not_found` ("Episode not found") and `search_unknown_movie` ("Movie not found").
- **Bazarr 1.6.2**: `episodes_history_actions`, and `blacklist_add_failed`, `delete_failed`, `sync_failed` and `not_found` recorded again so that they
  hold Bazarr's own words instead of a placeholder.
- The four refusal texts and the two 404 texts are fixed server messages and were added to the closed list of `tool/fixture_allow_list.dart` (the
  field `""`, a bare string); any other bare text is still redacted. `packages/modules/bazarr/test/contract/recorded_1_5_0_test.dart` reads each
  recording through the module.

Not recorded and not claimed: the answers of a search that finds (they are empty bodies), a failed job of 1.6.2 (`system/jobs` with a failed state),
a provider error in a search, history actions 3 and 6, and anything from a phone.

## Bazarr screens: device checklist

**Nobody has run this list.** Every box is unchecked and no result is recorded. The Bazarr screens were tested at widget level over recorded
fixtures and with fakes. No screen of Bazarr was opened on an emulator in the round above, and no real subtitle provider was reached. What Bazarr
offers and what is missing is in [bazarr-parity.md](product/bazarr-parity.md).

How to run it: a release build of the commit that is tagged, a Bazarr 1.6.2 (and one of 1.5.0 for the steps that name it) linked to a Sonarr and a
Radarr with a few titles: a series and a film with a language profile and a missing subtitle, a title with no language profile, one whose subtitle is
on the disk, and at least one **working provider** (the steps that search need one). A throttled provider helps for the Providers step. Search and
download only on titles and providers whose daily limit you can spend, and delete and blacklist only subtitle files you can lose. The words for
**Light, dark and true black**, **TalkBack** and **200%** are those of the Sonarr checklist above; **300%** is the largest text setting of the phone,
with every label whole and nothing cut or overlapped. State must always be a word and an icon as well as a colour. Write the date, device, Android
version, server version and the commit beside a box when you tick it; leave the box empty if you did not run the step.

Do not read a box here as a result. A step that fails is a new issue, not an edit of this list.

### Bazarr: what is left to run

All 49 steps below are unchecked. The order that covers the most with the fewest steps is:

1. **Bazarr tile on Home** (no longer applies), **Bazarr service page**, **Provider counts on the page**, **Subtitles page and its tabs**.
2. **Wanted board**, **Search from a Wanted row**, **Search several titles**, **Browse board**, **Posters on Browse and Wanted**, **A title with no language profile**.
3. **A title and its files**, **Search and download**, **Manual search**, **Match words, release names and the order**, **Download one candidate**, **Replace a file**, **Synchronize**, **Delete a
   file**, **Upload a subtitle file**, **Upload that is refused before it is sent**, **Upload when Bazarr cannot save it**, **The uploaded file is not kept**, **Blacklist and delete**, **Remove from the blacklist**, **Waiting for an answer**, **Leaving while it waits**.
4. **History**, **History by day**, **Blacklist tab**, **Providers**, **Providers read again by themselves**, **Language profiles**, **Status**, **Tasks and jobs**, **Updates and events**, **Redaction**.
5. **The Subtitles block on a series, an episode and a film**, **A server that is down**, **Bazarr 1.5**, **A wrong key and a wrong address**,
   **Update over the previous release**.
6. **TalkBack** and **300%** on every step that names them, once, on the phone.

The steps that only a real server and a working provider can answer are **Search from a Wanted row** to **Replace a file**, **Waiting for an answer**,
**Leaving while it waits**, **Providers**, **Redaction**, **A server that is down** and **Bazarr 1.5**.

### Home, the page and the tabs

- [ ] **Bazarr tile on Home.** No longer applies (discovery-first slice 6): Home has no tiles and shows no counts; the counts are on the page. Was: expect the number of movies and of episodes without subtitles, in words, an icon and a colour, and Bazarr's health.
  Nothing is sent when Home opens beyond reads. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Bazarr service page.** The same two counts, the versions of Sonarr and Radarr Bazarr is connected to (or "not connected"), health messages,
  and the shortcuts to Wanted, History, Browse, the providers and Status. A part that fails says so and offers **Retry**. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Provider counts on the page (the Home tile part no longer applies, discovery-first slice 6).** Under the two counts the page has "Subtitle providers" with Active (green, check),
  Throttled (orange, pause) and Not working (red, error icon) as tiles with a number, a word and an icon; with every provider active it reads "All N
  providers active". Throttle a provider in Bazarr (or break one provider's account) and pull to refresh: Home shows nothing of them (the Home tile line no longer applies, discovery-first slice 6). A tile opens the Providers screen. Stop Bazarr and pull: the wanted counts
  stay, the providers row says it could not be read or shows the last counts with their age and never "All N providers active". TalkBack reads a tile as
  "3 providers throttled, button". No recording of a provider throttled by its own limit exists yet (the recorded ones are a ConfigurationError and a
  ConnectionError with a wait): note the status words Bazarr shows for the provider you throttled. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Subtitles page and its tabs.** Wanted, Browse, History and Blacklist, with movies and episodes chips. A tab's name, count and state are
  spoken. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].

### Wanted, Browse

- [ ] **Wanted board.** Each row a coloured, badged title with "Missing: en, fr" (red), "Only forced or hearing impaired missing" (amber) or
  "Nothing listed as missing" (grey). The tab says "N movies are missing subtitles", or "50 of 120 loaded" while more remain, and **Show more** loads
  the next 50. Pull to refresh. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Search from a Wanted row.** The button of one missing language is named for the title and the language. Pressing it asks first and names
  the cost (every provider, daily limits, sent once). Confirm: the row says the request was sent, not that a subtitle was found. Look in Bazarr's
  History and Tasks: one search. TalkBack: [ ].
- [ ] **Search several titles.** Select titles (at most 10 titles and 20 requests, the ones over are refused with a word), confirm once: the dialog
  counts the requests and runs them one after another, each ending as requested, refused, no answer or not sent; a request with no answer stops the run and what was not sent is marked; **Stop after this request** ends it. TalkBack: [ ].
- [ ] **Browse board.** Movies and series as coloured rows (Complete, Missing N, No language profile, No episode files), the summary chips that filter,
  the sort by name, most missing and last aired, the name box with a capital and an accent. The sort and filter are kept after leaving. When Bazarr
  cannot be read the last board shows with its age. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Posters on Browse and Wanted.** With Bazarr's web login off (1.6.2) or on Bazarr 1.5.0, each Browse and Wanted row shows the title's poster
  at its start, and a title with none shows its initials. Switch Bazarr's web login on (Settings, General, Security, Authentication) and reopen the board:
  the posters go, the rows keep their colours, words and icons, no error banner shows, and one line says posters need Bazarr's web login to be off.
  Bazarr stays connected on the service page (its key is not marked rejected). Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Poster on the title, series and episode screens.** With Bazarr's web login off (1.6.2) or on Bazarr 1.5.0, a movie's screen and a series' screen
  show the poster beside the title, and an episode's screen shows its series' poster. A title with none shows its initials. At 200% and 300% text the
  poster sits above the title and "Missing" and the file buttons stay whole. With the web login on, the posters go, no error banner shows, and one line (the
  same as on Browse) says posters need Bazarr's web login to be off. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the poster is not read). 200%: [ ]. 300%: [ ].
- [ ] **A title with no language profile.** Orange, "No language profile: Bazarr does not search this title", with an icon, counted by the summary chip
  and absent from the Wanted tab. TalkBack: [ ]. 200%: [ ].
- [ ] **A series and its episodes.** The episodes under a heading per season, newest first (Season 2, Season 1, Specials, Other), each heading with its state word, icon, bar and "2 of 10
  episodes have every subtitle"; a complete season collapsed and opened by its heading; each episode tinted with its state word, "Missing: en, fr" and file count; **Missing only** with
  the number hidden; an episode with no video file reads **No file**; an episode opens its title. TalkBack headings: [ ]. 200%: [ ]. 300%: [ ].

### A title and its writes

- [ ] **A title and its files.** Missing languages with a search button each; the subtitle files with language and the end of the path visible, and two
  buttons per file. Tracks inside the video are not listed. The cost line is shown. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Search and download.** Press it for one missing language: it sends at once, with no question (the Wanted row asks, this does not), says "Search request sent", and the title is not
  said to have a subtitle until you refresh. Refresh after a minute: the file is listed, or Bazarr's History says nothing was found. Seconds to the
  file: [ ]. TalkBack: [ ].
- [ ] **Manual search.** Open it: one request that asks every provider (note the seconds: [ ]), each candidate with provider, language, score, what
  matches and what does not. An empty answer is worded and offers **Providers**. **Search again** asks again. TalkBack: [ ]. 200%: [ ].
- [ ] **Match words, release names and the order (#722).** In the manual search each candidate starts with a coloured chip and a percentage: Good match
  (80% and over, green, check icon), Fair match (60% to 79%, orange, warning icon) or Weak match (under 60%, red, error icon), then the provider, the
  language, the release name (up to two further releases on lines beginning "Also", then **Show N more releases** and **Show fewer releases**), the uploader when Bazarr sent one, and what matches. The line above the list
  writes the bands, and "Your video" names the file of the title, to compare with the release names (a very long name is cut in the middle and keeps its extension); with no path from Bazarr, or a path ending in a slash, it is left out. Best match
  first is the default; **Server order** restores Bazarr's order. A score outside 0 to 100 shows "Score: N" with no colour. A long release name wraps.
  Download still names its language and provider. Themes: [ ], [ ], [ ]. TalkBack: [ ] (one item per row, starting with the match word). 200%: [ ]. 300%: [ ].
- [ ] **Download one candidate.** Choose one for a language that has no file: it is sent at once, with no question, and reads "requested" for that candidate, once. A refused one can be tried again; one with no answer
  cannot be sent again. Seconds from the tap to the file: [ ]. TalkBack: [ ].
- [ ] **Replace a file.** Download a candidate for a language that already has a file: the confirmation says the file may be replaced; after it the
  list shows one file. TalkBack: [ ].
- [ ] **Synchronize.** On a file, **Synchronize**: the confirmation says in place, no copy, cannot be undone. Seconds on a feature-length video: [ ].
  Bazarr's History shows a synchronization. TalkBack: [ ].
- [ ] **Delete a file.** The confirmation names the file and says "This cannot be undone". After it the file is off the disk and the list is read
  again. A second tap on the same file while the first is working opens nothing. TalkBack: [ ].
- [ ] **Blacklist and delete.** On a History row of a download that is still on the disk: the confirmation names the title, the language and the
  provider and says Bazarr **deletes the file from the disk, which cannot be undone**, will not use that subtitle again and searches for a
  replacement. After it the row reads Blacklisted and the button is gone. On Bazarr 1.5: remove the file in Bazarr first, then try: the answer is a
  refusal and the row may nevertheless read Blacklisted. TalkBack: [ ].
- [ ] **Upload a subtitle file.** On a film and on an episode, tap **Upload subtitle file**: the Android picker opens and the .srt files you have are
  visible in it (note if not: [ ]). Choose one: a dialog lists the languages Bazarr has turned on and **Continue** is off until one is chosen. The
  confirmation names the file, the language, forced, hearing impaired and the video. Choose a language that already has a file: it says the file is
  replaced and the button reads **Upload and replace**. Confirm: "Upload requested" and **Check Tasks**; on Bazarr 1.6 the job then appears under
  Finished recently as "Uploading ...". Seconds from the tap to the file on Bazarr: [ ]. After a refresh the list shows the file. TalkBack: [ ]. 200%: [ ].
- [ ] **Upload that is refused before it is sent.** Choose a video file, an empty file and a file above 10 MB: each is refused with a message and
  nothing is sent (Bazarr's History shows nothing). Cancel at the picker, the language dialog and the confirmation: nothing is sent. TalkBack: [ ].
- [ ] **Upload when Bazarr cannot save it.** Upload for a video whose file Bazarr cannot find (a path that is not mapped): the message carries Bazarr's
  own words, once, and the app does not send again. Upload with Bazarr stopped half-way: the message says there was no answer and that it was not sent again.
  TalkBack: [ ].
- [ ] **The uploaded file is not kept.** After an upload, look for the file in the phone's app storage and cache (or reinstall-free check with a file
  manager): no copy of the subtitle remains. Done: [ ].
- [ ] **Remove from the blacklist.** On a Blacklist entry: the confirmation says Bazarr may download the subtitle again and that no file is deleted;
  after it the entry is gone. TalkBack: [ ].
- [ ] **Waiting for an answer.** Start a search and watch the note: on Bazarr 1.6 it is sent at once; on 1.5 it waits for the answer (up to 5
  minutes). A message that says there was no answer says the request may still be running and was not sent again. TalkBack reads the waiting text: [ ].
- [ ] **Leaving while it waits.** Start a search, go back at once, return after a minute: the item shows the request as sent or as with no answer, and
  Bazarr's History shows one search. A second tap during the wait opens nothing. TalkBack: [ ].

### History, blacklist, providers, profiles

- [ ] **Download figures on History.** Above the events, "Downloads and upgrades" with "Today and the 6 days before" and "Today and the 30 days before", each with a number of movies and
  of episodes in words. Download a subtitle in Bazarr, pull to refresh: the number rises. With Bazarr stopped the line reads "The download figures could
  not be read." with a refresh button and the events still list. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Downloads per day chart (#797).** Under each of the two periods a bar for every day: movies solid, episodes striped on top, a legend
  with a film and a television icon, the first and last date written under the bars as Bazarr sent them, and a line such as "7 downloads in 7
  days, most on 2026-12-10". Without Bazarr downloading for days the days read as a tick and a quiet chart, or "No subtitles downloaded in the last
  7 days". **Show table** lists date, movies and episodes of every day; **Show chart** returns. Bars and legend are told apart with colour
  removed (grayscale setting). Themes: [ ], [ ], [ ]. TalkBack reads the summary line once and the table rows as sentences: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **History.** Newest first, each event a badge with an icon and words (Deleted, Downloaded, Downloaded by hand, Upgraded, Uploaded, Synchronized,
  Translated; an unknown one reads Other with Bazarr's own description), the language, provider, score and Bazarr's time text. Blacklisted and Can be
  upgraded tags. Filters by action, language and provider narrow the loaded events. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **History by day (#732).** A heading for each day, the date only and never **Today** or **Yesterday** (the day is the server's own), above rows
  that show the time only. The heading says how many events of that day are loaded ("14 events loaded so far" while **Show more** is there, "14 events"
  when every event is loaded) and, where some are blacklisted, "2 blacklisted" with an icon. Bazarr gives no time zone: the day is the date Bazarr printed,
  so compare it with Bazarr's own History, ideally with the server in another time zone than the phone: no Today or Yesterday appears. A date more than a day ahead, or with a four-digit year, sits under **Date not given**. An event whose time Bazarr printed in another form sits under **Date not
  given** and keeps Bazarr's text. Tap **Show more**: the counts grow and no heading repeats at the seam. Choose an action, language or provider: the
  counts follow the rows left. TalkBack reads each heading whole and not as a button, and a row with the full date. Themes: [ ], [ ], [ ]. TalkBack: [ ].
  200%: [ ]. 300%: [ ].
- [ ] **Blacklist tab.** Movies and episodes: title, language, provider and time. An episode entry opens its series. TalkBack: [ ]. 200%: [ ].
- [ ] **Providers.** Each provider as a coloured badge with an icon and a word: Good, Throttled (with Bazarr's reason and when it tries again), Not
  working, Status unknown; throttled first. Nothing resets or edits one. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Providers read again by themselves.** Under the note the screen says "Read just now". Leave it open: about every minute it reads again (watch
  Bazarr's log: one request to `providers`, and no more) and the line returns to "Read just now". Reset a throttled provider in Bazarr's own web page: within a
  minute the phone shows it as Good with no tap. Wait three minutes with the Bazarr server stopped: the list stays, the line says "Read 3 minutes ago", a
  throttled provider reads "Tries again in 12 hours, as read 3 minutes ago" (the server's own words, never a clock time) and **Retry** shows; start Bazarr and
  tap **Retry**: it reads at once. Open another page over it, or press Home, and wait two minutes: Bazarr's log shows no request; come back: one request at
  once. Themes: [ ], [ ], [ ]. TalkBack: [ ] (reads the age first, once, and does not announce each re-read). 200%: [ ]. 300%: [ ].
- [ ] **Language profiles.** Each profile with its languages (forced and hearing impaired in words and icons), its cutoff and the titles that use it.
  Read only. A Browse row, a title and a series name their profile. TalkBack: [ ]. 200%: [ ].

### System pages and secrets

- [ ] **Status.** The version of Bazarr, Python, the operating system, the time zone, the start time and the connected Sonarr and Radarr versions; no
  folder path, no root folders and no disk space. TalkBack: [ ]. 200%: [ ].
- [ ] **Tasks and jobs.** Bazarr's scheduled tasks with its own words for the interval and the next run, **Running** while one works, and the jobs
  queue on 1.6 (none on 1.5). Under **Finished recently** the last failed jobs (Failed, red, with an icon) and then the completed ones, each with its finish time; Bazarr keeps only the last 10 of each, and loses them when it restarts ([#569](https://github.com/arr-client/arr-client/issues/569)). TalkBack: [ ]. 200%: [ ].
- [ ] **A request Bazarr took that then fails.** On Bazarr 1.6 start a search for a title whose file Bazarr cannot read, or download a candidate after it
  expired: the note says Bazarr took the request, which does not mean it worked, and offers **Check Tasks**. TalkBack: [ ]. 200%: [ ].
- [ ] **Check Tasks.** The button opens the tasks page with one read of the jobs; a pull down reads again; the failed job is at the top of **Finished
  recently** with its name and no folder, address or key. TalkBack: [ ]. 300%: [ ].
- [ ] **Bazarr 1.5 has no finished list.** Tasks shows no jobs and no error; the note after a request still offers Check Tasks. TalkBack: [ ].
- [ ] **Updates and events.** The latest releases with their notes; the log lines with the warnings and errors filter. TalkBack: [ ]. 200%: [ ].
- [ ] **Redaction.** Make Bazarr log an address, a path and a key (a provider with a wrong password, a path that is not mapped): none shows in Events
  or Status; an address shows as hidden and a key as [redacted]. TalkBack: [ ].

### Linked services, connection, upgrade

- [ ] **The Subtitles block on a series, an episode and a film.** On the Sonarr and Radarr screens of a linked Bazarr: the missing languages, the
  files and **Manage in Bazarr**, and the same writes with the same confirmations. It is absent where Bazarr is not linked. TalkBack: [ ]. 200%: [ ].
- [ ] **A server that is down.** Stop Bazarr: the page and each tab keep the last data with its age and offer **Retry**; the app does not
  freeze. Start it and expect it to read again by itself. TalkBack: [ ].
- [ ] **Bazarr 1.5.** Add Bazarr 1.5.0: it is accepted; a search or a download is answered inside the request; there is no jobs queue; a blacklist add
  whose file is gone is refused and may leave the row. A Bazarr older than 1.5 (for example 1.4.5) is refused as too old, with its version. TalkBack: [ ].
- [ ] **A wrong key and a wrong address.** The messages for a rejected key, a closed port, the address of another service and a sub-path with no
  Bazarr. TalkBack: [ ].
- [ ] **Update over the previous release.** Install this build over the one before it with your services in it: they, their sign-ins and accepted
  certificates are kept.
- [ ] **Light, dark and true black, and 300%.** Every Subtitles tab, the providers and profiles screens and the Bazarr page in each theme and at the
  largest text size: nothing cut, overlapped or unreadable. TalkBack reads every control's name and state. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 300%: [ ].

## Bazarr History and Blacklist rows with the poster (#795): device checklist

- [ ] **History rows show the poster.** With Bazarr's web login off, open Subtitles, History, for movies and for episodes: each event shows the poster of its title at the start, then the action badge (colour, icon and word), the Blacklisted and Can be upgraded tags, language, provider, score and time. An episode shows the poster of its series. Themes: [ ], [ ], [ ]. TalkBack: [ ] (one label per row, no poster announced). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Blacklist rows show the poster.** Open Blacklist for movies and for episodes: each entry shows the poster of its title instead of the block icon, and Remove from blacklist still works. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **The title's own history has no poster.** On a movie's or series' screen, Recent history shows no poster on its rows; the poster stays in the header. Traffic: [ ].
- [ ] **Refused posters and a long list.** With Bazarr's web login on, History and Blacklist show initials and one line saying posters need the login to be off, once, not per row. With login off, scroll a long history: posters are asked for only as rows are shown. Traffic: [ ].

## Bazarr: how long the writes take (#543)

The app waits up to 5 minutes for `PATCH {movies,episodes}/subtitles`, `POST providers/*` and `PATCH subtitles`, and 2 minutes for the manual
provider read. Those limits came from reading Bazarr's source.

**Measured on 2026-12-10 (UTC), with a local provider only** (the round above: Bazarr's `embeddedsubtitles`, a 2-minute silent video, no network).
**Bazarr 1.6.2 does not do the work inside the request**: it queues a job and answers `204` in 2 to 20 ms, and the job was done within 0.4 to 0.9 s.
**Bazarr 1.5.0 does the work inside the request.** So only 1.5.0 can reach the limits, and nothing here is near them:

| Request | 1.6.2 answer | 1.6.2 job done | 1.5.0 answer |
|---|---|---|---|
| Automatic search that finds (one episode) | 6 ms | about 0.8 s | 448 ms |
| Automatic search that finds nothing | 2 to 4 ms | 0.2 to 0.6 s | 72 to 104 ms |
| Download of one candidate; again, replacing | 3 to 6 ms | 0.6 to 0.85 s | 324 to 397 ms |
| Synchronization of a subtitle file | 4 ms | 0.65 s | 177 ms |
| Blacklist add (deletes the file); delete of a file | 16 to 19 ms | 0.02 to 0.65 s | 18 to 91 ms |
| Manual search (a read) | 59 to 106 ms | | 61 to 79 ms |

**Not measured, because no real provider was reachable**: the unticked lines below. A real provider's search, with three or more providers, and a
sync of a feature-length video are what can come near a limit; write the seconds beside each line, with the Bazarr version and the date. Raise a limit
if one run reaches 80% of it.

- [ ] **Automatic search of one movie and one episode** with three or more real providers: seconds [ ].
- [ ] **Download of one chosen candidate** from the manual search of a real provider: seconds [ ].
- [ ] **Synchronization of a subtitle file** of a feature-length video: seconds [ ].
- [ ] **Leaving the screen while it waits.** Start a search, go back at once, return after a minute:
  the item shows the request as sent or as with no answer, and nothing was sent twice (Bazarr's
  History shows one search).
- [ ] **A request that outlasts its limit** (stop Bazarr's network or block the provider): the message
  says there was no answer, that the request may still be running and was not sent again, and
  **Refresh** shows the real state. TalkBack reads the waiting text: [ ].

## qBittorrent against real servers

Verdict of round 1: **no crash, no data lost and no wrong answer in the app's requests, on qBittorrent 4.4.3.1, 4.4.5, 5.0.4, 5.1.4, 5.2.0 and
5.3.1. One limit was found and filed ([#622](https://github.com/arr-client/arr-client/issues/622), P3): a list of more than about 42,000 torrents
cannot be read.** qBittorrent stays **partly verified**: this round ran the app's adapters against six real qBittorrent servers; it opened no
screen, used no phone, and no torrent was downloaded from a peer. The app is read only for qBittorrent (decision of 2026-12-11), so nothing was
written by the app, and nothing here tests a write.

Date: 2026-12-11 and 12 (UTC; the containers' clock showed 2026-12-12, about 01:05 to 02:15). **How it was run**: no emulator and no APK. The app's
own code ran in throwaway Flutter tests (not committed): `InstanceSession` (the real sign-in with `QbittorrentSessionHandler`, the session cookie
stored in an in-memory profile database and replayed) over `InstanceHttpClient`, behind the module's allow-list client (`AllowListClient` with
`test/allow_list.dart`, which refuses any request that is not listed). Through it ran `probe`, the real `TorrentFeed` (`sync/maindata` with a kept
`rid`), `QbittorrentProgressAdapter` (`progress()` and `summary()`), the health and disk space reads, `TorrentDetailReader` (properties, files and
trackers), the API key kind, and `matchProgress`, the join of a library service's queue row with a torrent. Code under test: main at **2752ff25**. The
system pages (status, build and log, [#588](https://github.com/arr-client/arr-client/issues/588)) were not on main yet when they were run; they were run from the head of
pull request #603 (9d1a95d2), in a scratch copy of its tree, and #603 has since been merged into main. Setting the servers up (preferences, adding, rechecking and stopping torrents,
moving, making files unreadable, restarting, the API key) and reading the raw answers for comparison were plain `curl` and `podman exec`, not the app.
Each server was published on `127.0.0.1` only, because the app needs to reach it; DHT, peer exchange, local peer discovery, UPnP and a random port
were turned off, and anonymous mode on, so that nothing left the machine.

Servers, all throwaway containers of `lscr.io/linuxserver/qbittorrent`:

| Version | Image tag | Web API | Run as |
|---|---|---|---|
| 4.4.3.1 | `4.4.3` | 2.8.5 | an older 4.4 image |
| 4.4.5 | `4.4.5-r3-ls230` | 2.8.5 | the minimum named in the matrix and the dev stack's `qbittorrent-4` profile |
| 5.0.4 | `5.0.4` | 2.11.2 | first 5.x (states `stopped*`) |
| 5.1.4 | `5.1.4` | 2.11.4 | |
| 5.2.0 | `5.2.0` | 2.15.1 | first with an API key and a 401 for a wrong password |
| 5.3.1 | `5.3.1_v2.1.3-ls490` | 2.16.2 | the tested version and the dev stack's default (`latest` is the same 5.3.1) |

**No server below 4.4 and none newer than 5.3.1 was run**: the project's image has no 4.3 or older tag, and no 5.4 or later one. `5.1.0` and `5.1.2`
were pulled and not run. The refusal of an older version was run against a small stand-in server that signs in and answers `v4.3.9`, not against
qBittorrent.

Content: made-up torrents of random bytes (1, 2, 3, 5, 150 MiB and a 4 GiB sparse file), with a tracker that refuses connections, so that no
peer could ever be found; a magnet link with no source; and, for the scale checks, 42,609 torrents of 16 KiB with made-up hashes, added stopped.
Eight to ten torrents on every server, in the states below.

Containers, volumes, the network and the scratch files were removed afterwards.

### Results

"4.4" is 4.4.3.1 and 4.4.5; "5.0 and 5.1" is 5.0.4 and 5.1.4; "5.2 and later" is 5.2.0 and 5.3.1. **Answer** is how long the app's read took.

| Area | Check | Versions | Result |
|---|---|---|---|
| Connect | `probe` with the right user name and password: product, version, "not newer than tested" | all six | Pass: `v4.4.3.1`, `v4.4.5`, `v5.0.4`, `v5.1.4`, `v5.2.0`, `v5.3.1` accepted; 71 to 141 ms with the sign-in, 4 to 7 ms with the stored cookie |
| Connect | A wrong password | 4.4, 5.0 and 5.1 | Pass: `AuthFailed` (qBittorrent answers `200` with the text `Fails.`) |
| Connect | A wrong password | 5.2 and later | Pass: `AuthFailed` with the hint about the credentials or the host name (qBittorrent answers `401 Unauthorized`; the earlier versions answer `200 Fails.`) |
| Connect | A closed port; the web page of another program (`200`, HTML); an HTML `404`; a sub-path with nothing behind it (`/qbittorrent`, qBittorrent answers `404 Not Found` as text) | all six | Pass: `Unreachable` (5 to 12 ms), `ProxyInterception`, `WrongService`, `WrongService` |
| Connect | A server below the minimum | stand-in | Pass: `UnsupportedVersion`, version 4.3.9, minimum 4.4. **Not run against a real qBittorrent below 4.4** |
| Connect | The API key kind with a wrong key (`Authorization: Bearer`; qBittorrent answers `403 Forbidden`) | all six | Pass: `AuthFailed` for the API key |
| Connect | The API key kind with a real key (`app/rotateAPIKey`, 5.3.1 only; the endpoint answers `404` on 5.1.4) | 5.3.1 | Pass: probe and a read of 12,010 torrents with no sign-in and no cookie |
| Connect | The host-name check (qBittorrent's domain list set to another name) | all six | Pass: `401 Unauthorized` on the sign-in, `AuthFailed` with the hint; a request with the listed `Host` is answered. The API was locked from the app until the `Host` header was set by hand |
| Connect | The CSRF check: a request with another site's `Origin`, then another site's `Referer`, and with neither (the app sends neither) | all six | Pass: `401` for each foreign header; `200` with neither |
| Connect | An IP ban: the failure limit set to 1, one wrong password, then the right one (two sign-ins only) | 4.4.5, 5.3.1 | Pass: the second answered `403 Your IP address has been banned after too many failed authentication attempts.`; the app: `AuthFailed` with the "sign-in refused" hint. A restart of the container cleared the ban. **Not run on the other four**, and the ban was never provoked at the default limit of 5 |
| Sign in | The cookie: `SID` (4.4, 5.0 and 5.1; `200 Ok.`) and `QBT_SID_<port>` with an expiry (5.2 and later; `204` and no body) | all six | Pass: stored and replayed, one sign-in then the stored cookie |
| Sign in | A restart of the server with the old cookie held | all six | Pass: the next read got `403`, signed in again by itself (a new cookie) and answered in 71 to 122 ms |
| Sync | The first read with `rid` 0, then a read with the kept `rid`, nothing changed | all six | Pass: 8 to 10 torrents, first 95 to 175 ms; second 3 to 13 ms; on 4.4.5 and 5.3.1 the empty answer is `{"rid":2}` (9 bytes) |
| Sync | A torrent added (a magnet link), then deleted | all six | Pass: the partial answer added one row (counts changed), the next removed it (`torrents_removed`) |
| Sync | The server's own `rid` rules, by curl | all six | A new session asking for `rid` 57 gets `full_update` and `rid` 1. On 5.x the `rid` grows by one on every answer and a request that is not for the last one answered gets `full_update`; the same check with an old `rid` was not made on 4.4. The app only asks for the last `rid` it was given, and it takes `full_update` as a new list |
| Sync | Two readers with one cookie (a second `rid` 0 request between two reads) | 5.3.1 | The next read of the first reader got a full answer, which the app handles. The app has one reader per instance, so this does not happen in it |
| Scale | 1,009 torrents, first read and a read with nothing changed | 5.3.1 | 1.6 MB, 268 to 294 ms; 4 to 10 ms |
| Scale | 1,009 torrents | 4.4.5 | 531 ms; 117 to 119 ms |
| Scale | 5,009 torrents | 5.3.1 | 8.0 MB, 974 ms; 11 to 12 ms |
| Scale | 5,009 torrents | 4.4.5 | 5.5 MB, 1.7 s; **530 to 946 ms for an answer with nothing changed** |
| Scale | 20,009 torrents | 5.3.1 | 31.9 MB, 4.8 s; 7 to 13 ms |
| Scale | 20,009 torrents | 4.4.5 | 22.0 MB, 7.9 s; **2.7 to 3.3 s for an answer with nothing changed** (the server's own time: 2.2 to 2.6 s for the 9 bytes) |
| Scale | 41,009 torrents | 5.3.1 | Pass, near the limit: 65.3 MB (62.3 MiB), 13.7 s; 6 to 11 ms after |
| Scale | The 64 MiB limit: 42,609 torrents | 5.3.1 | **Fails**: the first answer is over 64 MiB, the read ends as `MalformedResponse` after about 10 s, and the next read starts again from `rid` 0 and fails the same way ([#622](https://github.com/arr-client/arr-client/issues/622)). The size is 1,593 bytes per torrent with these short names, so the threshold is about 42,100 torrents; real names, paths, categories and tags make it earlier. 4.4.5 sends 1,101 bytes per torrent (about 61,000 torrents); not reached there |
| Torrent | Properties, files and trackers of every torrent | all six | Pass: all answered and read; a magnet link with no metadata has no file and three trackers (DHT, PeX, LSD); a tracker that refuses has the status "not working" and the message `Connection refused` or `timed out` (5.x), 4.4 sends no message and the status "updating" |
| Server state | The connection status | all six | Pass: `connected` or `firewalled` (it changed by itself and after a restart), on every version. **`disconnected`** was made by naming a network interface that does not exist, on 4.4.5 and 5.3.1, and read as such with the health warning "disconnected" |
| Server state | Free disk space | 4.4.3.1, 4.4.5, 5.0.4, 5.1.4, 5.2.0 | `free_space_on_disk` is `-1`: the app shows no free space and no Disk space row. 5.3.1 sends a number (about 500 GB) and the app shows it |
| Server state | Speed limits, the share ratio | all six | Pass: limits `0` read as none; the ratio `-` of 4.4.5 with nothing uploaded is read as none, the others as `1.46`, `1.55`, `1.63`, `1.69`, `3.11` |
| States | `stalledDL`, `stalledUP`, `metaDL`, `downloading` (a magnet with a tracker, in the queue test), `error`, `missingFiles` | all six | Pass: each in its colour group and in words: 1 downloading (metadata), 3 or 4 stalled, 1 or 2 completed, 1 error and 1 missing files counted as errors, in the summary |
| States | **Paused against stopped**: `pausedDL` and `pausedUP` | 4.4 | Pass: counted under "Paused or stopped" (`pausedUP` as completed, paused) |
| States | `stoppedDL` and `stoppedUP` | 5.0 and later | Pass: the same. A `paused=true` on add is ignored by 5.x (the parameter is `stopped`); that is not the app's concern |
| States | `checkingUP`: a 4 GiB file rechecked | 4.4.5, 5.3.1 | Pass: seen for about 2 s, read as "checking" (grey), not counted in a group |
| States | `moving`: the 4 GiB file moved to another file system | 4.4.5, 5.3.1 | Pass: seen for 1.5 to 2 s, read as "processing" (grey); on 5.3.1 the save path still showed the old folder while it moved |
| States | `queuedDL` (queueing on, three active) | all six | Seen while the torrents were added; not counted in a group, as designed. Queueing was turned off for the rest |
| Join | The queue row of a library service matched with the torrent by hash | 5.3.1 with Sonarr 4.0.20.3014 and with Radarr 7.0.3.10918; 4.4.5 with Sonarr 5.0.0.3041 | Pass: the services send the hash in upper case (`downloadId`), qBittorrent in lower case; `matchProgress` found the torrent for either case and none for an unknown id; the state was "downloading" |
| System | `app/version`, `app/webapiVersion` and `app/buildInfo` through the status page's adapter | all six | Pass (from #603): the version, the Web API and Qt, libtorrent, Boost, OpenSSL and zlib; `platform` is missing before 5.0 and the page copes |
| System | `log/main`: the first page and the next, and "warnings and errors" | all six | Pass: 36 to 54 entries, 14 to 32 ms for the first page (the answer was 3.6 to 6.3 KB); time stamps in milliseconds on 4.4 and seconds on 5.x; addresses in a line replaced ("WebAPI login success. IP: [redacted][redacted]"); the "File error alert" and "Failed to restore torrent" lines read as warnings |
| System | A log of 12,055 entries (1.2 MB) | 5.3.1 | Pass: 295 ms for the first page; the app keeps the newest 2,000 and says the log was cut. **The "warnings and errors" filter then showed none, because the older warnings were outside the 2,000**: the cut notice is what tells the reader |
| Secrets | The diagnostic log after a refused sign-in and a banned one | 4.4.5, 5.3.1 | Pass: one entry ("HTTP post failed: Forbidden, status 403"); no password, no address |

**Which Servarr can sign in to which qBittorrent** (the "Test" of a qBittorrent download client entry, from a throwaway container of each, on one
podman network; user name and password):

| Servarr | qBittorrent 4.4.5 | qBittorrent 5.3.1 |
|---|---|---|
| Sonarr 4.0.20.3014 | Pass | Pass |
| Sonarr 5.0.0.3041 | Pass | Pass |
| Radarr 7.0.3.10918 | Pass | Pass |
| Lidarr 3.1.6.5079 | Pass | Pass |
| Readarr 0.4.18.2805 | Pass | **Authentication failure** ("Please verify your username and password": the password was right; the cause was not investigated) |
| Lidarr 2.0.7.3849 | Pass (Lidarr round 3, not run again) | **Cannot sign in** (Lidarr round 3, not run again) |

Sonarr 4.0.0.748 could not sign in to 5.3.1 either, as found in the Sonarr work. Observed: every Servarr listed signed in to 4.4.5; to 5.3.1 the ones marked Pass signed in and Readarr 0.4.18.2805 did not. A magnet link with no tracker is refused by Sonarr ("Magnet not supported by download client. Magnet Links without trackers not supported if
DHT is disabled") when qBittorrent's DHT is off; the releases of the queue test had a tracker address.

Defects of this round, ranked (data loss, wrong data, crash, missing feature, cosmetic): **none in the app's requests.** One limit was filed:

1. **A very long list cannot be read** ([#622](https://github.com/arr-client/arr-client/issues/622), P3): over about 42,000 torrents (fewer with real names)
   the first answer is over 64 MiB. The app now says "This list is too large to read" and stops repeating the download until you tap Retry
   (decision [2026-12-14-qbittorrent-list-too-large](decisions/2026-12-14-qbittorrent-list-too-large.md), #622). Nothing is wrong or lost; the list is not shown.
   The slowness of 4.4.x (2.2 to 3.3 s for each read of 20,009 torrents, felt from a few thousand) is the server's and is unchanged.
2. A reported claim was withdrawn: it looked as if the torrent's error reason ("error" text) were never read, but the reason exists from Web API 2.17.0,
   newer than the 2.16.2 of qBittorrent 5.3.1, as the [parity document](product/qbittorrent-parity.md) says; no tested version sends it
   ([#621](https://github.com/arr-client/arr-client/issues/621), closed).

Two documents said less than is now known and are corrected: the wiki's size limit (about 42,000 torrents with the shortest names, fewer with real ones),
and the Getting-started note on which Servarr cannot sign in to 5.x (Readarr 0.4.18 as well).

### Not run in round 1

- **Every screen, the release build and any device**: this round ran adapters, not widgets. Nothing was looked at: not the Torrents board and its chips, sort
  and search, the torrent screen and its three tabs, the qBittorrent page (its Home tile no longer applies, discovery-first slice 6), the Health and Disk space rows, the status and log pages, nothing
  at 200% or 300% text, in a dark theme or with TalkBack.
- **A real download**: no torrent was downloaded from a peer. The seeding, checking and moving torrents were local data; the downloading ones were made-up
  torrents with a tracker that refuses and a magnet link with no source. Not run: real speeds, an ETA that moves, a ratio that grows, a private tracker
  that sends its own message, a torrent with a hybrid (v2) hash, a torrent of many files, categories and tags on torrents (none was set), and
  `forcedDL`, `forcedUP`, `uploading`, `allocating`, `queuedUP` and `checkingResumeData`.
- **Versions**: nothing below 4.4.3.1 (4.3 and older have no image; the refusal was run against a stand-in) and nothing between the six that were run (4.4.0 to
  4.4.2 and 4.4.4, 5.0.0 to 5.0.3, 5.1.0 to 5.1.3 and 5.1.5 onward, 5.2.1 onward) or after 5.3.1. **Web API 2.17.0 and later**, which send the error reason of
  a torrent and a `WWW-Authenticate` challenge for a wrong API key, was not available.
- **Connect and failures**: HTTPS, a self-signed or changed certificate, basic authentication, a reverse proxy with a sub-path set in qBittorrent, a slow or cut
  answer, a ban at the default limit, a ban on four of the six, a "Bypass authentication for clients on localhost", an API key on 5.2.0, and the key's rotation
  while the app holds one.
- **Scale**: a real library of thousands of torrents with real names, categories and tags; the answer size with those; the phone's time and memory to
  read 40,000 torrents (the measures above are the server's and the adapter's, on a PC).
- **The queue rows of Lidarr and Readarr** against qBittorrent (only their sign-in was tried), and the app's own queue screens.
- **Notifications**: qBittorrent gives none ([#587](https://github.com/arr-client/arr-client/issues/587) is open and undecided).
- **What the app does not offer**: every write, which the decision of 2026-12-11 excludes.

What only a person or a device can check (a physical phone, TalkBack, a real downloading qBittorrent, the release-key update path) is, as for the other
services, not claimed by anything in this section ([the list](#sonarr-what-is-left-for-the-owner)).

## qBittorrent contract fixtures

New recordings, made from the containers above on 2026-12-11 and 12 (UTC), sanitised with `tool/sanitize_fixture.dart`, never written by hand:

- **qBittorrent 4.4.5** (`packages/modules/qbittorrent/test/fixtures/4.4.5`): `maindata_states` (a torrent in each of `stalledDL`, `stalledUP`, `metaDL`,
  `pausedDL`, `pausedUP`, `error` and `missingFiles`), `maindata_stopped`, `maindata_disconnected` (connection status `disconnected`),
  `maindata_checking` (`checkingUP`), `maindata_moving` (`moving`) and `trackers_unreachable`.
- **qBittorrent 5.0.4** (new folder) and **5.1.4**: `maindata_states`, `maindata_stopped` (`stoppedDL` and `stoppedUP`), `properties_complete`,
  `properties_waiting`, `files_complete`, `files_waiting` and `trackers_unreachable` (5.0.4 also `app_version` and `app_webapi_version`).
- **qBittorrent 5.3.1**: `maindata_states`, `maindata_stopped`, `maindata_disconnected`, `maindata_checking`, `maindata_moving` and `trackers_unreachable`.
- The three tracker messages (`Connection refused`, `timed out` and `skipping tracker announce (unreachable)`) are fixed texts of libtorrent and were added
  to the closed list of `tool/fixture_allow_list.dart` (the field `msg`, with a test); any other message is still replaced. A tracker's own address
  (for example the machine's addresses in the endpoint list of 5.x) is replaced by a placeholder. `packages/modules/qbittorrent/test/contract/recorded_round_test.dart`
  reads each recording through the module: the counts, the connection, the health warning, the states, the details of 5.0.4 and 5.1.4, and the trackers.

Not recorded and not claimed: a torrent with an error text (no tested version sends one), `forcedDL`, `forcedUP`, `uploading`, a list of thousands, the
status and log pages of 5.0.4, 5.1.4 and 5.2.0 (those of 4.4.5 and 5.3.1 were recorded with #588), and anything from a phone.

## qBittorrent screens: device checklist

**Nobody has run this list.** Every box is unchecked and no result is recorded. The qBittorrent screens were tested at widget level over recorded
fixtures and with fakes. No screen of qBittorrent was opened on an emulator in the round above. qBittorrent is read only in the app, so no step here
changes anything in it; what it offers and what is missing is in [qbittorrent-parity.md](product/qbittorrent-parity.md).

How to run it: a release build of the commit that is tagged, a qBittorrent 5.3.1 (and one of 4.4.5 for the steps that name it) with a few torrents: a
downloading one (a real one from a source you may use, or a made-up one with no source), a stalled one, a completed one that seeds, a stopped or paused
one, one with a missing file, one with a category and a tag, and a private one. A second qBittorrent that is **disconnected** (the network interface
named in its settings does not exist) helps for the Health steps. Turn nothing on that you cannot turn off again. The words for **Light, dark and
true black**, **TalkBack** and **200%** are those of the Sonarr checklist above; **300%** is the largest text setting of the phone, with every label
whole and nothing cut or overlapped. State must always be a word and an icon as well as a colour. Write the date, device, Android version, server
version and the commit beside a box when you tick it; leave the box empty if you did not run the step.

Do not read a box here as a result. A step that fails is a new issue, not an edit of this list.

### qBittorrent: what is left to run

All 30 steps below are unchecked. The order that covers the most with the fewest steps is:

1. **Add qBittorrent**, **qBittorrent tile on Home** (no longer applies), **qBittorrent service page**.
2. **Torrents board**, **Filter, sort and search**, **Paused or stopped**, **Refresh**, **Keeps updating**, **Torrents board shows speeds and connection (#777)**.
3. **A torrent and its Details**, **Files and Trackers**, **Nothing private is shown**, **A torrent removed meanwhile**.
4. **Health and Disk space on Home**, **Disconnected and firewalled**.
5. **Queue rows of the library services**, **A torrent says what it is for (#729)**, **A server that is down**, **A wrong password and a wrong address**, **A long list**.
6. **qBittorrent 4.4**, **API key**, **Behind a reverse proxy**, **Update over the previous release**.
7. **TalkBack** and **300%** on every step that names them, once, on the phone.

The steps that only a real, downloading qBittorrent can answer are **Torrents board**, **A torrent and its Details**, **Queue rows of the library
services** and **A long list**.

### Connect, Home and the page

- [ ] **Add qBittorrent.** With a user name and password: **Test connection** says "Connected to qBittorrent 5.3.1"; **Add service** keeps it. A server
  of 5.x newer than the tested version shows the version note. Nothing is changed in qBittorrent. TalkBack: [ ].
- [ ] **qBittorrent tile on Home.** No longer applies (discovery-first slice 6): Home has no tiles and shows no counts; the counts are on the page. Was: the number of torrents downloading, completed or seeding, stalled, paused or stopped and in error, each with a word
  and an icon as well as its colour, the download and upload speed, and the connection. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **qBittorrent service page.** The same counts, the speed limits as numbers, the connection, the free disk space (5.3 and later only), the
  totals downloaded and uploaded and the share ratio, and a **Torrents** button. A part that fails says so and offers **Retry**. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ]. 300%: [ ].

### The Torrents board and a torrent

- [ ] **Torrents board.** Each torrent is a row tinted by state, with the state in words and an icon, a progress bar with the percent, size, speeds,
  time left, ratio, seeds and peers, the day it was added, its category and its tags. Purple for downloading, green for completed or seeding, red for
  error and missing files, orange for stalled, queued, paused and stopped, grey for checking and moving. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
  300%: [ ].
- [ ] **Filter, sort and search.** The chips (All, Downloading, Completed, Paused or stopped, Stalled, Error) show counts and filter; the sort by
  name, added, progress, speed and size; the name box ignores case and accents; the category and tag choices. The sort and filters are kept for the
  next visit and the text is not. TalkBack: [ ]. 300%: [ ].
- [ ] **Paused or stopped.** Pause a torrent in qBittorrent's own page (the app cannot). On 4.4 the row says **Paused**, on 5.x **Stopped**; both are counted
  under **Paused or stopped**. A completed one that is paused or stopped says "Completed, paused" or "Completed, stopped". TalkBack: [ ].
- [ ] **Refresh.** Pull down, then add and remove a torrent in qBittorrent: after **Refresh** only the change appears (the first read is whole, the next
  ones are small). The list keeps its place. TalkBack: [ ].
- [ ] **Keeps updating.** Open the Torrents board while a torrent downloads: its percent, speed and time left move by themselves about every 4 seconds
  without a pull; the list keeps its place, the search text, the filters and the sort. Open a torrent: the same on its screen. Open the qBittorrent
  page (the tile on Home no longer applies, discovery-first slice 6): the counts and the speeds move and the speed graph fills at about 15 readings a minute. Switch to another app for a
  minute and come back: it reads again at once and no reading was taken meanwhile. Stop qBittorrent: the last data stays with its age and the wait
  grows to 30 seconds; start it and the readings come back. TalkBack: [ ]. 300%: [ ].
- [ ] **Torrents board shows speeds and connection (#777).** Open the Torrents board while a torrent downloads: above the filter chips a strip reads "Down 4.2 MiB/s (limit 10.0 MiB/s)" with a purple down arrow, "Up 120 KiB/s (no limit)" with a green up arrow, and a badge with an icon and a word: **Connected** (green), **Firewalled** (orange) or **Disconnected** (red). With qBittorrent's network interface made unavailable so that it is disconnected, and every torrent Stalled, one sentence under the badge says "qBittorrent has no connection; torrents cannot download or seed." The numbers move about every 4 seconds without a pull. Stop qBittorrent: the strip stays, goes grey, keeps the last numbers and says "As read N minutes ago", never a zero speed; start it and the colours come back. The list and the filter chips below are unchanged. Themes: [ ], [ ], [ ]. TalkBack: [ ] (one sentence, "Connected. Down ..., up ...", not announced again at every update). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **A torrent and its Details.** Tap a row. Details: size, downloaded, uploaded, wasted, share ratio, speeds, time left, when it was added and
  completed, time active and seeding, pieces, connections, seeds and peers, and whether it is private (5.x only). The state, name and progress stay
  above the tabs. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Files and Trackers.** Files: a card per file with its name inside the torrent, progress, size and the priority in words (Skipped, Normal, High,
  Maximal, Mixed). Trackers: the host only, the tier, the status in words and an icon (Disabled, Not contacted, Working, Updating, Not working), the
  peers, seeds, leeches and downloads, and the message; DHT, PeX and LSD are named. TalkBack: [ ]. 300%: [ ].
- [ ] **Nothing private is shown.** Not a tracker's address, not a magnet link, not a folder, not a file's folder, not a passkey, anywhere in the board
  and the torrent screen. A tracker with an IP address reads "Tracker N, address hidden". A
  tracker message with an address in it shows the address hidden.
- [ ] **A torrent removed meanwhile.** Open a torrent, delete it in qBittorrent's page, pull to refresh: the screen says it no longer exists. TalkBack: [ ].
- [ ] **A torrent says what it is for (#729).** With a Sonarr, Radarr, Lidarr or Readarr that has a torrent in its queue from this qBittorrent: on the
  Torrents board and on the torrent's screen the torrent says "For: Show Name, S01E02" (or the movie, album or book) with its poster or cover and the
  state in colour, icon and word; a tap on that line opens the item and a tap on the rest of the row opens the torrent. A season pack says "For N items"
  and lists them. With two Sonarr instances the line names the service. A torrent added by hand shows nothing extra. The chips **In a library queue**
  and **Not in a queue** count and filter, and the footnote says only torrents in a queue are matched. Stop the Sonarr: "Not in a queue" goes away and
  the footnote says a queue could not be read. Turn third-party artwork off: the generic icon shows, the state keeps its word and icon, and no
  poster is fetched. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].

### Health and what the library services show

- [ ] **Health and Disk space on Home.** No longer applies (discovery-first slices 5 and 6): Home has no Health or Disk space section; they are on the page and the Service health page. Was: a disconnected qBittorrent shows a warning "disconnected", a firewalled one "firewalled", free space under 5 GiB
  a warning; on 4.4 to 5.2 no disk space is shown, because qBittorrent does not send it. No notification is sent for them. TalkBack: [ ].
- [ ] **Disconnected and firewalled.** The connection line on the page (the tile no longer applies, discovery-first slice 6) in words and an icon for **Connected**, **Firewalled** and
  **Disconnected**. TalkBack: [ ].
- [ ] **Queue rows of the library services.** On the Sonarr, Radarr, Lidarr and Readarr queue rows and queue entries of a download that qBittorrent holds:
  "qBittorrent: 56% - Downloading, 138 KiB/s, under 1 min", and the torrent's state in words. A row whose torrent qBittorrent does not have shows no
  qBittorrent line. TalkBack: [ ]. 200%: [ ].
- [ ] **A long list.** With several thousand torrents: the board opens, scrolls, filters and sorts without freezing; the first read may take seconds; a
  later read is quick. Memory stays reasonable on a small phone. 300%: [ ].

### Failures and other servers

- [ ] **A server that is down.** Stop qBittorrent: the page and the board keep the last data with its age and offer **Retry**; the app does not
  freeze. Start it and expect it to read again by itself. TalkBack: [ ].
- [ ] **A wrong password and a wrong address.** The messages for a rejected password, a closed port, the address of another service, a sub-path with no
  qBittorrent, and a host name qBittorrent refuses (the message names the host name). After a few wrong tries qBittorrent bans your address: the message
  says the sign-in was refused. TalkBack: [ ].
- [ ] **qBittorrent 4.4.** Add qBittorrent 4.4.5 with a user name and password: it is accepted; the states read **Paused**; no free disk space is shown; a
  tracker that refuses has no message. A qBittorrent older than 4.4 is refused as too old, with its version. There is no API key on 4.4. TalkBack: [ ].
- [ ] **API key.** On qBittorrent 5.2 or later, make a key in its settings, add the service with the key: it connects and reads. A wrong key says the
  key was refused. A key behind basic authentication is explained. TalkBack: [ ].
- [ ] **Behind a reverse proxy.** The service under a sub-path, behind a sign-in page and with basic authentication: the sign-in works, the board
  reads, and a proxy's own page is named as such. TalkBack: [ ].
- [ ] **Update over the previous release.** Install this build over the one before it with your services in it: they, their sign-ins (the user name
  and password of qBittorrent) and accepted certificates are kept.
- [ ] **Light, dark and true black, and 300%.** The board, the torrent screen's three tabs, and the page (the tile no longer applies, discovery-first slice 6) in each theme and at the largest text
  size: nothing cut, overlapped or unreadable. TalkBack reads every control's name and state. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 300%: [ ].
- [ ] **Speed graph.** Open the qBittorrent service page while a torrent downloads and another seeds: after two readings a solid purple line (download) and
  a dashed green line (upload) appear with the speed now and the highest as text, a down and an up arrow in the legend, and **Show as table** gives the same
  numbers. Pause the network: the lines stop with a message, no zero is drawn; reopen the page and the graph starts again. No request beyond the board's own,
  nothing saved. Themes: [ ], [ ], [ ]. TalkBack: [ ] (reads the download and upload sentences). 200%: [ ]. 300%: [ ].
- [ ] **Sort and Seeding chip.** With a downloading, a seeding, an idle seeding and a paused finished torrent: **Time left** puts the downloading one
  first and the finished ones last; **Ratio** puts the highest first; **Seeds** the most first; the **Seeding** chip counts and shows only the seeding
  ones (idle and forced included), with its icon and word in green, and the count it says to TalkBack matches the list. Themes: [ ], [ ], [ ]. TalkBack: [ ].
  200%: [ ]. 300%: [ ].
- [ ] **A torrent with an error.** Make a torrent fail (a read-only folder): record the reason qBittorrent gives (5.x with Web API 2.17.0 or later) and
  whether the app shows it cut short and with addresses and paths hidden. No version of the round sent an error text.
- [ ] **No writes.** Look for any button that pauses, removes, adds, sets a limit, a category or a tag, or opens qBittorrent's settings: there must be
  none, and qBittorrent must show no change after a whole session.

### System pages

- [ ] **Status and Events.** Open Status from the qBittorrent service: versions, Web API version and, where qBittorrent gives them, platform, Qt,
  libtorrent, Boost, OpenSSL and zlib. Events lists qBittorrent's log newest first, paged and filtered by level, with torrent names, folders, trackers and
  addresses hidden (an unquoted torrent name can still show: record it). On 5.3.1 the time reads right (seconds), on 4.4 too (milliseconds). There is no
  Tasks or Updates section and no notification for qBittorrent. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].

## Seerr against real servers

Verdict of round 1: **no crash, no data lost and no wrong answer in the app's requests, on Seerr 3.5.2 and Jellyseerr 2.7.3. No defect of the app was found, and no issue was filed.** The round did find
differences between the two servers that the app already handles and that the contract tests now record (below). Seerr and Jellyseerr stay **partly verified**: this round ran the app's adapters
against one real server of each product; it opened no screen, used no phone and no TalkBack, and no download happened. **Overseerr 1.35.0 was started and could not be set up** (its wizard needs a
Plex account), so only its probe ran.

Date: 2026-12-12 and 13 (UTC). **How it was run**: no emulator and no APK. The app's own code ran in a Flutter test harness that is committed and skipped unless `SEERR_ROUND` names a
configuration file (`packages/modules/seerr/test/real_server`; CI does not run it, so the 14 checks never touch a server). It builds a real `InstanceSession` (the real sign-in with
`SeerrSessionHandler`: CSRF cookie, `X-XSRF-TOKEN`, session cookie kept in an in-memory profile database and replayed) over `InstanceHttpClient`, behind the module's allow-list client
(`AllowListClient` with `test/allow_list.dart`, which refuses any request that is not listed). Through it ran `SeerrModule.probe`, `SeerrSessionHandler` (local, Jellyfin, API key and Quick
Connect through `QuickConnectHandler`), the account and session reads, `SeerrDiscoveryAdapter` (shelves, genres, networks, studios, search, related, detail, title standing, season choices,
episodes), `SeerrDestinationAdapter`, the request form's plan (`RequestPlan` and `RequestBlock`) beside what the server answered, `SeerrRequestAdapter` (request, list with every filter and sort,
approve, decline, retry, delete, issues, comments, quota), `SeerrRequestBoard` and `SeerrHealth`, and the core `NotificationEngine` (pending request, own request update, failed request). Code under test: main at **ea2104b9**. Setting the servers up (Jellyfin users and library, linking Radarr and Sonarr in Seerr, the permission and
quota of an account, stopping and starting a container) and reading raw answers for comparison were plain `curl`, `podman` and the servers' own pages and API, not the app.

Servers, all throwaway containers started with their own project name and ports on `127.0.0.1`:

| Role | Image | Version |
|---|---|---|
| Seerr | `ghcr.io/seerr-team/seerr:v3.5.2` | 3.5.2 (the tested version) |
| Jellyseerr | `docker.io/fallenbagel/jellyseerr:2.7.3` | 2.7.3 (the last 2.x) |
| Overseerr | `docker.io/sctx/overseerr:1.35.0` | 1.35.0: started, setup not finished |
| Jellyfin | `docker.io/jellyfin/jellyfin:10.11.11` | users `admin`, two members and a local-only account were made |
| Radarr (two) | `lscr.io/linuxserver/radarr:7.0.3.10918-ls328` | one as the HD server, one as the 4K server |
| Sonarr | `lscr.io/linuxserver/sonarr:4.0.20.3014-ls329` | |

**Network, as allowed**: Jellyfin sat on an internal network with no route out. Seerr, Jellyseerr, Radarr and Sonarr were also on a network with outbound access, because Seerr needs TMDB for every title
and image and Radarr and Sonarr need their metadata servers; Seerr and Jellyseerr also reached GitHub for their update check. Overseerr was on the outbound network only. No indexer, no download client and no
media file existed, so nothing was downloaded. The Radarr and Sonarr series and movies were added by Seerr itself, from requests, and were named after real films and shows on TMDB. Every container, volume and network was
removed afterwards.

**Not run**: Overseerr beyond its probe (a never finished setup answers `401` to `auth/me`; the API key from its file was refused as `AuthFailed`, and so was a made-up user; the quiet status was answered `400` and read plain). **Any version of Seerr below 3.5.2 or of Jellyseerr other than 2.7.3.**
A real download, `downloadStatus` and the progress of a request. Plex and Emby sign-in. A server whose Jellyfin is down. Every screen, a phone, TalkBack, a notification shown on a device, the background
worker (the engine ran in a test, called by hand). HTTPS, a reverse proxy and a changed certificate (the sub-path check used a plain path that does not exist). The Sonarr and Radarr pages' Request button.
Writes the app does not make (users, settings, servers, notification agents).

### Results

"S" is Seerr 3.5.2, "J" Jellyseerr 2.7.3, "O" Overseerr 1.35.0. **Pass** means the app's adapter gave the answer a screen would need and nothing in it was wrong or lost.

| Area | Check | Versions | Result |
|---|---|---|---|
| Connect | `probe` with an API key (the first administrator): product, version, permissions | S, J | Pass: `Seerr 3.5.2`, `Jellyseerr 2.7.3`, not newer than tested; 100 to 250 ms with the sign-in |
| Connect | `probe` with a Jellyfin account (administrator and a member), a local account, a wrong API key, a wrong local password, a wrong Jellyfin password | S, J | Pass: signed in with each; a wrong one is `AuthFailed` (18 to 205 ms) and the next probe was latched out, as designed. A Jellyfin account used as a local one, and a local account as a Jellyfin one: `AuthFailed` |
| Connect | A closed port; the address of Radarr; a sub-path (`/seerr`) with nothing behind it | S, J | Pass: `Unreachable` (4 ms), `WrongService` (7 to 8 ms), `ProxyInterception` (58 to 110 ms) |
| Connect | The quiet status (`status?checkUpdateAvailable=false`) | S | Pass: answered `200` without `updateAvailable` (3 to 7 ms) |
| Connect | The quiet status | J, O | Pass: answered `400`, and the probe read plain `status` (5 to 8 ms with GitHub reachable). The 5.2 s wait of the plain read that the decision of 2026-12-12 measured on containers with no network was **not seen**: with outbound access the plain read took 5 to 140 ms, and on Seerr with its network taken away after a restart it took 32 ms. The wait on a server that cannot reach GitHub was not reproduced |
| Connect | Versions below, at and above the table (a stand-in that answers `status` and `auth/me`: 1.33.2, 1.34.0, 2.0.0, 3.0.0, 9.9.9) | stand-in | Pass: 1.33.2 `UnsupportedVersion` (minimum 1.34); 1.34.0 Overseerr; 2.0.0 Jellyseerr; 3.0.0 Seerr; 9.9.9 Seerr, newer than tested. **Not a real server of these versions** |
| Connect | A session the server ended (a logout made by curl with the stored cookie) | S, J | Pass: the next read signed in again by itself and answered; not latched |
| Connect | Jellyfin Quick Connect: initiate, check before and after Jellyfin authorised the code (with an administrator token, by Jellyfin's own API), authenticate, then the session's `auth/me`, then a check of an unknown secret and a second authenticate | S | Pass: a code and a secret; check `false` then `true`; a cookie; the session read as the administrator; an unknown secret is `QuickConnectExpired`; a second authenticate issued a cookie again |
| Connect | Quick Connect switched off in Jellyfin | S | Pass: `QuickConnectUnavailable` |
| Connect | Quick Connect | J | Pass: `QuickConnectUnsupported` (Jellyseerr 2.7.3 answers `404`, as recorded before) |
| Account | The Account page's reads: name, kind (Jellyfin, local), administrator, rights, 4K movies and series available, quota, whether the account sees every issue | S, J | Pass for every account: an administrator's rights include `manageRequests`, `chooseDestination` and `viewRequests`; a member's include `request4kMovies`; the local account has a quota of 1 movie and 2 series in 7 days; the API key reads as the first administrator. A local account has no display name the app shows (the server answers its email, which the app hides, as designed) |
| Discover | Trending, popular and upcoming movies, popular and upcoming series, each two pages; genres (19 movie, 16 series), browse by genre, network (Netflix) and studio (Marvel); search "matrix", "the", an empty search, a search with an accent ("amélie") and a second page; related titles; a title's page | S, J | Pass (S: wire bodies kept; the text log of this part was overwritten): 20 titles a page and `more`; the search of nonsense gave 0 titles; an unknown title is `ServerError(500)` on J (the server's answer; the same on S in the issue and movie reads). Every title was "unknown" state, because nothing was requested yet |
| Title | The standing of a series (13 seasons for The Big Bang Theory, 5 for Stranger Things), the season choices, the 17 episodes of a season, as an administrator and as a member | S, J | Pass: a member does not see everyone's requests (`seesEveryone=false`) and an administrator does; every season was selectable on a title with no request (the standing was read before any request was made, and not again after) |
| Destinations | The servers and quality profiles by name: movie standard (Radarr HD, profile 1080p), movie 4K (Radarr UHD, profile Ultra-HD), series standard (Sonarr HD), series 4K (none) | S, J | Pass: the profiles listed are those of the Radarr and Sonarr (`Any`, `SD`, `HD-720p`, `HD-1080p`, `Ultra-HD`, `HD - 720p/1080p`); a member's read of the movie destinations answered with one server |
| Request | A member's movie, series (seasons 1 and 2), 4K movie, and a second request for the same movie in standard quality; the form's plan against the server | S, J | Pass: the form said "waiting" and the server answered `pending` (status 1) each time (a 4K request and a standard one for the same title were both accepted, as the form allowed); the same movie again was refused as `Conflict`, "Request for this media already exists.", and the form had said `requested` beforehand |
| Request | An account without the 4K right sent a 4K request anyway; a movie another member had asked for | S, J | Pass: `Validation`, "You do not have permission to make 4K movie requests."; `Conflict` for the other member's request. The form had said "not permitted" and "requested" beforehand; the harness sent them anyway to see the servers' words |
| Request | An administrator's movie, a movie with the chosen server and the HD-720p profile, a 4K movie, a series season, a series with no season | S, J | Pass: the form said "approved at once" and the server answered `approved` (status 2); the movies appeared in Radarr (HD or 4K server), monitored, with the quality profile of the default or the one chosen (profile 3 for HD-720p); a series with no season was refused by the app before sending (nothing sent). **On J both series appeared in Sonarr (monitored, season 1 only). On S, Sonarr held no series 15 s after the approved series request, and the request still read as approved and processing; the cause was not investigated (the containers were gone when this was noticed), and it is the server's doing, not the app's** |
| Request | The quota: a local account with 1 movie in 7 days asked for a second movie | S, J | Pass: `Validation`, "Movie Quota exceeded."; the quota read `1/1/7` after the first. The form's own block for the second attempt differed: `requested` on S, none on J (a second attempt on another title said `requested` on both); the reason was not investigated, and the server refused in every case |
| Lists | All, pending, processing, available and failed, movies, series, oldest first, by change time, mine; as an administrator, a member and an account that sees nothing | S, J | Pass: the administrator saw the 8 requests, the member their 4, the local account none (the list answered, empty); a filter and a sort were accepted by both servers; `failed` was empty until Radarr was stopped |
| Board | The service page's counts: pending, processing, available, declined, failed; the member's own scope | S, J | Pass: `everyone` for an administrator (4 pending, 4 processing, none failed), `own` for a member (4 pending) and the local account (none); `request/count` has no `failed` member (confirmed on both) and S sends a `completed` member that J does not |
| Manage | Approve a pending request; decline a pending one; approve or decline again; approve a declined one; decline an approved one; retry one that has not failed; delete | S | Pass: approve and decline answered `approved` and `declined`; a repeat, a decision on a decided request and a retry of a request that has not failed were refused as `Conflict` (409): "Only pending requests can be approved or declined.", "Only failed requests can be retried." |
| Manage | The same | J | **Different**: Jellyseerr 2.7.3 answered `200` to all of them. A repeated approve gave `approved` again, a decline of an approved request gave `declined`, an approve of a declined one gave `approved`, a retry of a request that had not failed gave `approved`. The app names the status the server returned and reads the list again, so the screen is right either way |
| Manage | A member approving their own request; a member deleting another member's pending request; approving or declining another's | S | Pass: `Forbidden` for each |
| Manage | The same | J | Pass for approve, decline and the member's own approve (`Forbidden`). **A member deleted another member's pending request, and a member deleted their own approved request, with `200`** (Seerr refuses both). The app offers delete to a manager and to the owner of a pending request only; the server accepts more than the app asks |
| Manage | Deleting a request twice; approving a request that does not exist | S, J | Pass: `NotFound` |
| Issues | Report an issue on a title, a report with an empty message, a member without the right, comment as a member and an administrator, resolve as the owner and as an administrator, reopen, the list for each kind of account, an issue that does not exist | S, J | Pass: the report came back `open`, type video, with the comment; an empty message is `Validation`; an account with no issue right was `Forbidden` and its list `Forbidden`; resolve and reopen answered; the member saw the issue; an issue that does not exist answered `500` and the app says the server failed, as the app maps any `500`. The server's wording for a missing issue is `Issue not found.` with `500` (recorded) |
| Failure | The engine's first check, then two requests by a member, the same check again, an approval and a decline by the administrator, then the same again | S, J | Pass: nothing on the first check; two `pendingRequest` notices; nothing on the repeat; one `ownRequestUpdate` for the approval and one for the decline; nothing on the repeat. The engine offered `pendingRequest`, `ownRequestUpdate` and `failedRequest` to the administrator |
| Failure | Stop Radarr, make an approved request, wait 3 s, read the failed list, the board and the health | S, J | Pass: the request became `failed` (status 4) in about 3 s and the list, the request itself and the board counted it (`failed=1` on S, `failed=2` on J, where the member's earlier approved request failed with it). **The servers did not report Radarr as unreachable**: `unreachable` stayed empty and the health read gave nothing on both servers, because the `serviceErrors` of the failed-requests list come from a quality-profile call that Seerr caches in memory for 3,600 s and Jellyseerr never sends them. A later recording on Seerr 3.5.2 with Radarr stopped settled it: after a restart of Seerr the first read named Radarr (`requests_failed_cold_cache.json`), with a warm cache it named none (`requests_failed_warm_cache.json`) ([#639](https://github.com/arr-client/arr-client/issues/639), decision of 2026-12-15). **A device check of the warning must restart Seerr after Radarr or Sonarr is stopped and before the app reads** |
| Failure | The engine after the request failed, and again | S, J | Pass: one `failedRequest` notice per failed request (two on J), then nothing on the repeat |
| Failure | Start Radarr and retry | S, J | Pass: `retry` answered `approved`, the failed list and the board were read again (`failed=0` on S; on J the member's other failed request stayed failed, as it was not retried), and the movie was in Radarr |
| Failure | Stop the 4K Radarr and Sonarr, read the board and the health | S, J | Pass as above: nothing unreachable reported, with a warm cache (see the cold cache recording above) |

### What the round settled and what it did not

- Settled by real servers: the sign-in kinds and their refusals; the CSRF and cookie handling over the real `connect.sid` and `XSRF-TOKEN`; the form's plan and the server's answer agree for a member, for an
  administrator, for the 4K right and for an existing request; the destinations; request, list, board, approve, decline, retry, delete and issues on Seerr 3.5.2 and Jellyseerr 2.7.3, including the refusals in
  the servers' own words; Quick Connect on Seerr 3.5.2 and its absence on Jellyseerr 2.7.3; the three notice kinds of the engine on both.
- Not settled: why Sonarr held no series on Seerr 3.5.2 ([#640](https://github.com/arr-client/arr-client/issues/640)); why the form's block over quota differs ([#641](https://github.com/arr-client/arr-client/issues/641)); any notice on a device; any screen; Overseerr. The wire-level waits of a server with no
  network were not reproduced.
- Found and not an app defect: Jellyseerr 2.7.3 does not refuse a repeated decision, a retry of a request that has not failed, or a member's delete of another member's request. The app
  makes none of those calls for such accounts.

### Seerr and Jellyseerr differences recorded

| Question | Seerr 3.5.2 | Jellyseerr 2.7.3 |
|---|---|---|
| Approve or decline a request that is not pending | `409`, "Only pending requests can be approved or declined." | `200`, the decision is replaced |
| Retry a request that has not failed | `409`, "Only failed requests can be retried." | `200`, the request is approved again |
| A member deletes an approved request of their own | `403` | `200` |
| A member deletes another member's pending request | `403` | `200` |
| Quick Connect | works (`auth/jellyfin/quickconnect/*`) | `404` |
| `request/count` | has `completed` | has no `completed` |
| `status?checkUpdateAvailable=false` | `200` | `400` |
| A missing issue | `500`, "Issue not found." | `500`, "Issue not found." |

## Seerr contract fixtures

New recordings, made from the containers above on 2026-12-12 and 13 (UTC), sanitised with `tool/sanitize_fixture.dart`, never written by hand:

- **Jellyseerr 2.7.3** (`packages/modules/seerr/test/fixtures/2.7.3`, 44 new files): `auth_local`, `auth_local_wrong`, `auth_jellyfin`, `auth_jellyfin_wrong`; `discover_trending`,
  `discover_movies`, `discover_movies_upcoming`, `discover_tv`, `discover_tv_upcoming`, `search`, `tv`; `request_created_user`, `request_created_admin`, `request_created_admin_4k`,
  `request_created_admin_tv`, `request_created_chosen`, `request_created_tv`, `request_duplicate`, `request_no_4k`, `request_over_quota`,
  `quota_exhausted`, `request_count`, `requests_failed`, `requests_member_all`, `requests_mixed`; `approve`, `approve_again`, `approve_forbidden`, `approve_missing`, `decline`,
  `decline_again`, `retry`, `retry_not_failed`; `issue_created`, `issue_comment`, `issue_resolved`, `issue_reopened`, `issue_forbidden`, `issue_missing`; `service_radarr`,
  `service_radarr_server`, `service_radarr_4k_server`, `service_sonarr`, `service_sonarr_server`.
- **Seerr 3.5.2** (`packages/modules/seerr/test/fixtures/3.5.2`, 7 new files): `approve_forbidden`, `approve_missing`, `issue_forbidden`, `issue_missing`, `issue_reopened`,
  `quota_exhausted`, `retry_not_failed`.
- **#664, 2026-12-15 (UTC)**: `requests_destination` of Seerr 3.5.2 and of Jellyseerr 2.7.3 (`GET request`; Seerr 3.5.2 holds six requests, three with a chosen profile and three made with the defaults; Jellyseerr 2.7.3 holds three, two with a profile and one with the defaults), recorded from throwaway containers (Seerr v3.5.2, Jellyseerr 2.7.3, Jellyfin 10.11.11 and one Radarr 7.0.3 from `tool/devstack/compose.yaml`) and sanitised with `tool/sanitize_fixture.dart`; the containers, volumes and network were removed.
- Two texts of Seerr, `Only failed requests can be retried.` and `Issue not found.`, were added to the closed list of `tool/fixture_allow_list.dart` (the field `message`, with a test);
  any other message is still replaced. `packages/modules/seerr/test/contract/recorded_round_test.dart` reads each recording through the module: the created requests and their statuses,
  the refusals in the servers' words, the repeated answers of Jellyseerr read as the status they carry, the refusals of approvals and issues, the quota, an issue from report to reopening,
  the request list and the shelves; on Seerr, the `409` of a retry and the refusals.

Not recorded and not claimed: Overseerr 1.35.0 (no writes, no sign-in), Quick Connect on Seerr (it was recorded before), the Account page's answers beyond `auth/me`, any real `downloadStatus`, a
a cold-cache `serviceErrors` answer made in this round for a Sonarr that was stopped (the earlier recording `requests_failed.json`, #610, holds a Radarr and a Sonarr entry of servers that never answered, and the round's own recordings name Radarr only), and anything from a phone.

## Seerr screens: device checklist

None of these boxes is ticked. The round above ran no screen, no device and no TalkBack. Tick a box only after running the step on a phone, and write the date, device, Android version, server
version and the commit beside it; leave a box empty if you did not run the step. A step that fails is a new issue, not an edit of this list.

- [ ] **Add Seerr, Overseerr or Jellyseerr.** With an API key, a local account, a Jellyfin account and, on Seerr 3.x with Jellyfin, Quick Connect: **Test connection** names the product and version. Themes: [ ]. TalkBack: [ ].
- [ ] **Request from Discover.** A movie and a series (with seasons) as a member and as an administrator: the form says whether it is approved at once or waits, and the request is shown in the list. TalkBack: [ ]. 200%: [ ].
- [ ] **Approve, decline, retry and delete.** Each asks first and names the status the server returned. TalkBack: [ ].
- [ ] **A request whose answer is lost.** Request a movie, cut the connection as the answer would arrive, then refresh: the screen says the request arrived and shows the status; a request of another account is not called yours. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **A failed request.** Stop Radarr, request as an administrator, and see the failed request and the notice. TalkBack: [ ].
- [ ] **Seerr page (the Home tile no longer applies, discovery-first slice 6).** The request counts, and, on Seerr only, whether a stopped Radarr or Sonarr shows as a server Seerr cannot reach (stop it, restart Seerr, then open the page: a warm cache shows nothing; Jellyseerr and Overseerr never show it; #639). Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Requests list.** Colour, word and icon of each state, the filters by state, type and owner, and the sort. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Seerr requests keep updating (#774).** As an administrator open Requests with a waiting request, then approve that request from the Seerr web page: within about 30 seconds the row changes from orange "Waiting for approval" to purple "Approved" by itself, its Approve and Decline buttons go, and the place in the list, the filter and the sort stay. Delete a request on the web page: its row leaves. Open the Approve question and wait a minute: nothing is read behind it. Open a title from the list, wait a minute, come back: it reads again. Put the app in the background for two minutes: no request leaves the phone. With the server unreachable the rows stay with "Saved data from ..." and Retry, and Approve is off; with the server back it recovers by itself. After a read is more than a minute old the line "Read N minutes ago" shows (words and a clock icon). On Issues, resolve an issue on the web page: its word changes. Press Approve, approve the same request on the web page while the app's question is open, then confirm: the app says it is no longer waiting and sends nothing. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the age line is plain text; a failed read is said once). 200%: [ ]. 300%: [ ]. Traffic: [ ].
- [ ] **Title page.** The state of each season, its episodes and the requests of the title; as a member, other accounts' requesters are not shown. TalkBack: [ ]. 200%: [ ].
- [ ] **Server and quality profile.** As an account with the advanced request right, choose them by name in the form; as a member, no choice is offered. TalkBack: [ ].
- [ ] **Quality profile of a request.** As an account with the advanced request right, request a movie with a chosen profile, then as an administrator open the request list: the row says "Quality profile: ..." and so does the question before Approve; a request made with the defaults says none. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Issues.** Open, Resolved and All with counts, a report on a series with a season and an episode, resolve and reopen. As a member the counts are the account's own and a line says so. TalkBack: [ ]. 200%: [ ].
- [ ] **Home rows with poster and state colour (#679).** No longer applies (discovery-first slice 6): Home has no Overview and no request or download rows. Was: Overview with a waiting and an own request and an active download of a movie, an episode, an album and a book: each row shows its poster or cover, the request's standing as a chip with colour, icon and word, and the download's state badge; third-party artwork off gives the placeholder. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Account page.** Who is signed in and what the account may do; with an API key the page says it is the first administrator. TalkBack: [ ].
- [ ] **Second request over a quota.** Compare the form's block with the server's refusal (#641). TalkBack: [ ].
- [ ] **Discover rows (#703).** On Upcoming movies and Upcoming series, then Trending and a search: each row shows a calendar icon with the release date (the first air date of a series) and, on Upcoming only, "today", "tomorrow" or "in N days"; up to two lines of the synopsis with an ellipsis; the first two genre names; and the request state chip as before. A title already out shows only its date. A title without a synopsis or date shows no empty line, and turning the server off after the list loaded leaves the rows readable without genres. Themes: [ ], [ ], [ ]. TalkBack reads the name, the date and the state: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Seerr Discover as a poster grid.** On Discover tap the grid button: posters with a coloured
  badge (icon and word, and 4K where it exists), the list button brings the list back, the choice is
  kept after closing the app, the place in the list stays about the same, **Show more** and the hide
  switch work, tapping a poster opens its title page. With artwork off: initials, no images. At 200%
  and 300% text the names wrap and nothing is cut. Themes: [ ], [ ], [ ]. TalkBack: [ ] (one button per
  poster: name, type, year, state). 200%: [ ].

- [ ] **Seerr Discover by genre, studio and network (#806).** On Discover open the **Genres** chip: Movie
  genres and Series genres appear (one read each); choose one and its titles list with their state chips,
  **Show more** and refresh keep the choice, the selected chip "Genre: name" returns to the usual lists. On a
  title page tap a genre, a studio (movie) and a network (series): Discover opens on that list. A server that
  lacks a list says it does not offer it; stop the server and open Genres: the message has **Retry**.
  Artwork off: initials, no images. Themes: [ ], [ ], [ ]. TalkBack: [ ] (chips named, selected state
  announced). 200%: [ ]. 300%: [ ].

## Search from a calendar row (#714): device checklist

- [ ] **Search from a calendar row (#714).** In the agenda, the month list, and the week guide (Upcoming on Home no longer applies, discovery-first slice 6), press and hold a missing episode: a menu offers Search and Interactive search; Search says the service accepted it, Interactive search opens the release page; a downloaded, unaired or not monitored episode offers no menu; a missing movie of Radarr does the same. With the server stopped, Search says why it failed. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].

## Service picker: device checklist

- [ ] **Add service.** With a new profile, Home shows the first-run screen with the **Add service** button (the cards under it no longer apply, discovery-first slice 6). **Add service** opens the picker: cards under Library, Downloads, Requests, Subtitles and Indexers, each with the mark, the name, the category, what the service is for and what the form asks for. Tap one: the form of that service opens (title "Add" and its name). Themes: [ ], [ ], [ ]. TalkBack: [ ] (each card is one button read as name, category, what it is for, what it asks for). 200%: [ ], 300%: [ ] (one column, nothing cut off).
- [ ] **Services list.** Each service shows its coloured mark beside its name; a service whose type this build lacks shows the grey mark and "Not supported by this version". Themes: [ ], [ ], [ ]. TalkBack: [ ].

## Missing count on the Home tile (#678): device checklist

Superseded: discovery-first slice 5 removed the count from the tile. Do not run these steps; see "Quiet Home and Activity" below.

- [ ] **Missing on a Sonarr, Radarr, Lidarr and Readarr tile.** Expect a red "N missing" chip with an icon while the service has missing items, none when it has none, and the number the Wanted screen shows. Pull down on Home and the number is read again. Themes: [ ], [ ], [ ]. TalkBack: [ ] ("12 missing" is in the tile's sentence). 200%: [ ]. 300%: [ ].
- [ ] **A service that is down.** Its tile shows no missing count and no error of its own; the other tiles still show theirs. TalkBack: [ ].

## Queue split on the Home tile (#724): device checklist

Superseded: discovery-first slice 5 removed the counts and the badge. Do not run these steps; see "Quiet Home and Activity" below.

- [ ] **Downloading, needs attention and waiting.** With a queue holding a moving download, a paused one, a failed one and an import blocked one, the tile of Sonarr, Radarr, Lidarr and Readarr says "N downloading" (purple, downloading icon), "N need attention" (red with an error icon, orange with a warning icon when none failed) and "N waiting" (clock icon); five failed entries never read "downloading". The numbers match the Activity badge. TalkBack: [ ].
- [ ] **Marked as seen and the tap.** After Mark all as seen on Activity the tile leaves the attention count out and says "N marked as seen"; a tap on the attention count opens Activity with the Warning filter on, a tap elsewhere opens the service. Themes: [ ], [ ], [ ]. At 320 dp and 300% text nothing is cut off. TalkBack: [ ].

## Home remembers its view (#730): device checklist

Replaced by the Tonight feed (discovery-first slice 6): Home has no Services and Overview views any more, so the two steps below no longer apply; the section stays as the record of what was checked before.

- [ ] **Services or Overview, kept.** On Home choose Overview, close the app from the recents list and open it again: Home opens on Overview with Overview selected, and never shows Services first. Choose Services, close and open again: Services. A new profile opens on Services. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the selected view is announced as selected). 200%: [ ]. 300%: [ ].
- [ ] **Each profile has its own.** With two profiles, choose Overview on one and leave the other on Services; switch with the profile button: each shows its own view. A profile made as a copy starts on the view of the one it was copied from. TalkBack: [ ].

## Seerr title facts (#702): device checklist

- [ ] **Backdrop, name, tagline, genres, running time and release line.** Open a movie and a series from Discover on a Seerr and a Jellyseerr: the backdrop is a banner with the poster raised over it, the name is read as a heading, and the tagline, genre chips, running time and a release line with an icon and words (Released, Releases with the days left, In production, Airing, Ended, Cancelled) follow. A title the server gives no backdrop or no genres shows no empty space or the word "null". Themes: [ ], [ ], [ ]. TalkBack: [ ] (the banner is not read; Synopsis is a heading). 200%: [ ]. 300%: [ ].
- [ ] **Third-party artwork off.** With third-party artwork turned off, the title page shows no banner and nothing is fetched from image.tmdb.org for it. Traffic: [ ].
- [ ] **A long synopsis.** The synopsis folds to four lines with **Show more**, opens in full and folds again with **Show less**; at 300% text on a narrow phone nothing is cut off. TalkBack: [ ].
- [ ] **Trailer and teaser.** On a title whose server lists a YouTube trailer, **Watch the trailer on YouTube** asks first, **Cancel** opens nothing and **Open** opens YouTube or the browser outside the app. A title with no YouTube video shows no button. TalkBack: [ ].

## Seerr person photos (#808): device checklist

- [ ] **Photos on the title page.** Open a movie and a series on a Seerr and a Jellyseerr: the director or the creators have a round 40 dp photo inside their button, and **Cast**, once opened, shows a round 40 dp photo beside each name and character, a person icon where the server gives no picture. Scroll the cast: photos appear as the rows come into view. Themes: [ ], [ ], [ ]. TalkBack: [ ] (each row is read as name and character, a director or creator as the name, never the photo). 200%: [ ]. 300%: [ ]. 320 dp: [ ] (the photo stays 40 dp, the name wraps).
- [ ] **Portrait on the person page.** Open a person from the cast: a portrait sits beside the name, the department, the birth and place lines, with the biography and the titles below; a person without a picture shows the person icon. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the portrait is not read). 300% at 320 dp: [ ].
- [ ] **Third-party artwork off.** With third-party artwork turned off, the title and person pages show person icons and nothing is fetched from image.tmdb.org or the server's picture proxy for a person; turn it off while the page is shown and the photos go. Traffic: [ ].

## State of a search result in the library (#766): device checklist

- [ ] **A result in the library says its state.** Search for a series and a movie a Sonarr and a Radarr hold, one downloaded, one missing, one downloading and one not monitored: under each name the line "In <service>" is followed by a coloured chip with an icon and a word (Downloaded green, Missing red, Downloading purple, Unmonitored, Unreleased, Needs attention orange), and a series says "34 of 40 episodes" when it has them. A title held by two instances says each service with its own state. Tap a result: it opens as before. Themes: [ ], [ ], [ ]. TalkBack reads the title, the service, then the state: [ ]. 200%: [ ]. 300% at 320 dp (the chip wraps under the name): [ ].
- [ ] **A state that is not known is not guessed.** After the saved library of a service is more than a day old (device clock moved on, no refresh) or was never read, the result says "In <service>" and "State not read", with no chip and never Downloaded. Open the library once, search again: the chip returns. Traffic: no request per result: [ ].
- [ ] **Third-party artwork off.** The results show the poster placeholder, keep their state chip, and no image is requested. Traffic: [ ].

## Needs attention band on Home (#725): device checklist

Superseded: discovery-first slice 5 removed the band. Do not run these steps; see "Quiet Home and Activity" below.

- [ ] **The band with a service down, one signed out and one with a health error.** On Home, above the tiles, a band says Needs attention with the number of rows; each row has an icon, words and the service's name, red before orange, then by name. Cannot be reached has Try again; Signed out says Fix sign-in and opens that service's settings; a health row opens the service page, where the same number of errors is listed. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the heading is announced when the number of rows changes, not on every refresh; a row is read as what is wrong, then the service). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Downloads, requests and torrents.** With a failed download in Sonarr and another in Radarr, one row says "2 downloads need attention" with both names and opens Activity with the Warning filter on, listing exactly those two. With Seerr as an account that approves requests, "N requests waiting for approval" opens its request list; with an errored torrent in qBittorrent, "N torrents with an error" opens its page. TalkBack: [ ].
- [ ] **More than five rows.** With six causes, five rows show and "1 more" opens the Overview, where it shows the sixth and Show fewer; at 150% text and more only two rows show, with the button for the rest. TalkBack: [ ].
- [ ] **All clear, and not before.** With every service healthy the band is one green line with a check icon, "Everything is working, read at" the time. While the app starts it says "Checking your services" and never the green line; with one service switched off it is left out; with every service switched off there is no band. Themes: [ ], [ ], [ ]. TalkBack: [ ].
- [ ] **Profile switching.** Switch to a profile whose services are all well: the band changes to the green line, and back. TalkBack: [ ].

## Seerr issue rows with the poster (#775): device checklist

- [ ] **Issue rows show the poster.** As an account that sees issues, open Issues: each row shows the poster of its title, the status chip first (colour, icon and word), the title name and year, the type as a chip with an icon, the season and episode, the reporter and the day. Issues of the same title read the title once. Themes: [ ], [ ], [ ]. TalkBack: [ ] (one label per row in the order status, title, type, scope, reporter, day, with the hint "Opens the issue"). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Show title.** The button under a row opens the title page and is read as "Show title" with the name; a tap on the rest of the row opens the issue, whose header shows the poster. TalkBack: [ ].
- [ ] **A title that cannot be read, and artwork off.** With Seerr unable to answer for one title (stop the media server behind it or block its address), the row says "Title not read" with the type and the TMDB number, shows the placeholder and still opens. With third-party artwork off every row shows the placeholder and nothing is fetched from image.tmdb.org. Traffic: [ ].
- [ ] **A long list.** Scroll a list of more than 40 issues: titles are read only for the rows that were shown, a few at a time. Traffic: [ ].

## Wanted counts (#765): device checklist

- [ ] **Counts on the headers and tabs.** On Wanted with a Sonarr and a Radarr holding more than one page of missing items, each service header says "N episodes missing" or "N movies missing" (a chip with an icon and words), the tabs read "Missing N" and "Cutoff unmet N" with the sum of the services, and "Showing 20 of N" sits beside Show more, which reads "Show more of Name, M remain". Switch to Unmonitored: the numbers change to the unmonitored lists. (The Home tile that counted monitored items only no longer exists.) Themes: [ ], [ ], [ ]. TalkBack: [ ] ("Missing, 412"). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **A service that fails after a good read.** Stop the server and pull down: the count says "as last read", the tab shows a history icon and the stale notice gives the age; a service that never answered shows no count. TalkBack: [ ].
- [ ] **Select mode.** Select, tick two rows: the bar says "2 selected of N". TalkBack: [ ].

## Download totals and client figures on Home (#728): device checklist

- [ ] **Speed, time left and the totals line.** With a Sonarr or Radarr and a qBittorrent in one profile and two torrents downloading, the part about Home's Overview no longer applies (discovery-first slice 6: Home has no Overview and no Active downloads rows), and the same line heads the Activity queue, which shows, above the rows, "N downloading" (purple, downloading icon), the speed of both added up with "in all" and "first done in about M min" (the shortest time the client gives). Each row that matches a torrent shows the same "qBittorrent: 56% · Downloading" and speed lines as the Activity queue; a row no torrent matches shows the server's figures only. The same line heads the Activity queue. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the count is announced when it changes, the speed is not). 200%: [ ]. 300% at 320 dp (the line wraps): [ ].
- [ ] **Stuck, failed and an unreadable client.** A failed entry is counted in "N need attention" (red with an error icon, orange with a warning icon when none failed) and not in "downloading". Stop qBittorrent: the rows keep the server's figures, the speed and time are gone from the line (never "0 B/s in all", also when a torrent reports no speed), and a notice says the live progress is unavailable with Retry. With no qBittorrent in the profile there is no speed word anywhere. TalkBack: [ ].

## Seerr counts open the list (#810): device checklist

- [ ] **Each count opens its list.** On the Seerr page with waiting, processing, available and failed requests, tap each count and the line "N requests are waiting for your approval": Requests opens with that chip selected, the rows are the same requests (own or everyone's, as the page says), and back returns to the page, which reads its counts again. A count of nothing and **Declined** are not buttons. The line "N issues are open" opens Issues on Open. Change a request on the web page before opening the list: the line above the filters says how many the page counted and how many the list shows. Themes: [ ], [ ], [ ]. TalkBack: [ ] ("3, Waiting for approval, button, opens the list"). 200%: [ ]. 300%: [ ]. 320 dp: [ ].

## Service health page (discovery-first slice 1): device checklist

All 4 steps below are unchecked. On a phone, with a release build of the tagged commit and a Sonarr, a Radarr, a qBittorrent, one service switched off at its port and one with a wrong key in one profile.

- [ ] **Reached from Settings.** More, Settings: the entry **Service health** with a monitor icon sits under Notifications and opens the page, which says what it is in one line and has a refresh button. Home is unchanged by it. TalkBack: [ ].
- [ ] **A section for each service.** Each enabled service has its own heading (name, then kind), a dot with the words Reachable, Not reachable, Signed out or Checking, its health checks with the level in words and an icon (Error, Warning, Notice), its disks, and for a client or a library the downloads that need attention and the torrents with an error or not moving. Two services of one kind are two sections. The unreachable one offers **Try again**, the signed out one **Sign in again**. Themes: [ ], [ ], [ ].
- [ ] **Read, loading and failed.** Stop a server and pull down: its health and disks say they could not be read with Retry, never "No problems reported". While a read runs the heading shows a loading bar. A saved answer shows the age. Traffic: [ ].
- [ ] **Large text and a narrow phone.** At 320 dp wide and 300% text nothing is cut off or overlaps, every row can be reached and tapped (at least 48 dp), and the page reads on with TalkBack in order. Watch the traffic while the page is shown: it asks for the health checks and disks of each service once when opened and again only on a refresh, and for nothing that Home does not ask. TalkBack: [ ]. Traffic: [ ].

## Quiet notifications (discovery-first slice 2): device checklist

- [ ] **Trouble is quiet, content is not.** Update over an install that had notifications on, then open Settings, Notifications: download problems, health problems and (Seerr) failed requests sit under a "Service health" heading below the other switches, with the line "Quiet: no sound and no pop-up.", and every switch you had left off is still off. Turn on "Download failed or needs attention" and have a download fail: Android's app notification settings list one channel "Service health" with importance Low, the old channels "Download problems", "Server health" and "Failed requests" are gone, and the notification arrives without a sound or a pop-up. Switch on "Item imported" and import something: the notification reads "<title> is ready to watch" with no release name, and Imports keeps its sound as before.

## Cinematic dark surfaces (discovery-first slice 3): device checklist

- [ ] **Darker surfaces, same screens.** Open Home, a service page, a library list, a title page and Settings in the dark theme and in true black: the background is near black (pure black in true black), cards and sheets are a step lighter and still separate from the background, all text is readable, and every state keeps its word and its icon beside its colour. Light is unchanged. With dynamic colour on, the surfaces are the wallpaper's as before. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ]. 320 dp: [ ].

## Poster rail, poster card, typographic tile and read stamp (discovery-first slice 4): device checklist

- [ ] **A rail of posters.** Run this once a screen shows a poster rail (the Tonight feed, discovery-first slice 6). Swipe a rail sideways: it scrolls smoothly, a part of the next poster always shows at the edge, and a long rail does not stutter. Posters are 104 dp wide on a phone. A poster in the library shows a small corner chip with an icon and, from 104 dp, its word. With third-party artwork off, or a picture that does not load, the tile shows the title in bold, the year and kind under it and a thin bar at the top, never a blank box. With a keyboard or switch access, Tab goes to See all, then each poster in order, and Enter opens one. A rail whose data is old shows a dim dot and "Read at 20:04" under its heading. Themes: [ ], [ ], [ ]. TalkBack: [ ] ("Recently added, 12 titles", then "The Bear, In library, 3 of 12, button"; the stamp reads "Last read at 20:04"). 200%: [ ]. 300%: [ ]. 320 dp: [ ].

## Quiet Home and Activity (discovery-first slice 5): device checklist

All 4 steps below are unchecked. On a phone, with a release build of the tagged commit, a Sonarr with a download that needs a manual import, a qBittorrent with a stalled torrent, a Seerr with a request waiting, one service switched off at its port, one with an untrusted certificate and one with a wrong key. The Needs attention band, the Activity badge, the queue alerts box and the trouble counters of the tiles belong to older sections above and are gone. Home has no Services and Overview views and no tiles since discovery-first slice 6: where a step below says "both views of Home" or "tile", read the Tonight feed and its services strip (see "Tonight feed is Home" below).

- [ ] **Home is quiet.** On both views of Home there is no Needs attention band, no banner, no Health, Disk space or Active downloads section, no count of problems, stalled torrents, missing items or waiting requests on a tile, and no red or orange on a tile. The Activity entry of the bottom bar has no badge. The switched-off service has one line with a cloud icon, "<name> is not reachable" and the reason below; the one with the untrusted certificate says so and has **Review certificate**, which opens the review; the one with the wrong key has the row **Sign in again to <name>** and "Sign in again" on its tile. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the lines are read as buttons with their reason, none is announced by itself). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **The trouble is one tap away.** Activity, Queue: the first chip of the row is **Needs a look: N** with the number of downloads that need a look, and it appears only when there is one (or one marked as seen). Tap it: only those downloads are listed, the same N, including "Needs manual import" and "Import blocked". Tap it again: the whole queue returns. Settings, **Service health** lists the unreachable and signed out services, the stalled torrents and the same downloads. TalkBack: [ ] ("Needs a look, N downloads", selected or not).
- [ ] **Mark these as seen, and show them again.** With the chip on, a quiet row at the top of the list has **Mark these as seen**; it asks first and says that it only hides the count on this device; after it the chip says 0 and the row offers **Show N seen again**, which brings the count back. The downloads stay listed and nothing is sent to a server. TalkBack: [ ].
- [ ] **Large text and a narrow phone.** At 320 dp wide and 300% text, the chip, the row, the lines on Home and the tiles are not cut off or overlapping and can all be reached and tapped (48 dp). With third-party artwork off nothing differs. Themes: [ ], [ ], [ ]. TalkBack: [ ].

## Tonight feed is Home (discovery-first slice 6): device checklist

All 4 steps below are unchecked. On a phone, with a release build of the tagged commit, a Sonarr, a Radarr and a Lidarr that each have something airing today, something out in the next weeks and something imported in the last days, one service switched off at its port and one with a wrong key in one profile.

- [ ] **Home is the feed, with the services at the bottom.** Open Home: there is no Services and Overview switch. From the top come rows of posters headed Tonight, Coming soon, Recently added, New music and Music coming soon, each only when it has something in it, with the services (**Your services**, **Manage services**, **Service health**) after the last row. Swipe a row sideways: it scrolls smoothly and part of the next poster shows at the edge. Tap a poster: its title page opens; **See all** opens the calendar or the library. Themes: [ ], [ ], [ ]
- [ ] **Posters say what they are.** Each poster carries the title, a chip with an icon and a word (Downloaded, Downloading) where the state is known, and when it airs or was added ("Today", a weekday or a date). Nothing is red or orange. TalkBack reads each poster as title, state, day and place in the row ("1 of 12"), and each row heading as a heading. TalkBack: [ ].
- [ ] **Trouble stays reachable, quietly.** The service that is switched off says "Not reachable" under its name in Your services and has its line at the top of Home; the one with a wrong key says "Sign in again" and a tap opens its settings. **Service health** opens the health page. There is no banner. Stop one server and pull to refresh: its posters read before stay with "Read at" and a dim dot; the other rows are unchanged. Traffic: [ ].
- [ ] **Artwork off, large text, a narrow phone and nothing to show.** With third-party artwork off no poster picture is asked for and each poster is a plain tile with its title (watch the traffic). At 320 dp wide and 300% text no title or word is cut off or overlaps, every item can be tapped (48 dp), and the services strip scrolls sideways. A profile with no service keeps its first-run screen with **Add service**; one whose services have nothing to show says "Nothing to show yet" with **Open calendar**. Themes: [ ], [ ], [ ]

## Shared title header (discovery-first slice 8): device checklist

All 3 steps below are unchecked. On a phone, with a release build of the tagged commit, a Sonarr, a Radarr and a Seerr that list fanart, one series, one movie and one Seerr title with no fanart, and third-party artwork switched on and off.

- [ ] **Sonarr series page.** Open a series with fanart: the picture fills the width, darkens toward the bottom and the title (or the series' logo, where Sonarr has one) sits over the dark part and is easy to read on a bright picture too. The poster sits beside the years, network and runtime, with the rating and two genres as chips. A series with missing episodes shows one wide **Search automatically** button that starts the same automatic search as before (no second Search button below); a series that is downloading, up to date, not out yet or airing later today shows words with an icon and no button. Scroll: the picture moves with the page, with no parallax. Turn third-party artwork off: the page opens with the title in large letters on a plain panel and no picture. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the title first, as a heading; then the button or status; then the facts). 200%: [ ]. 300%: [ ]. 320 dp: [ ]. Animations off in Android: [ ].
- [ ] **Radarr movie page.** The same on a movie: **Search automatically** while there is no file; **Available, Bluray-1080p** (the quality of the file) once there is one; year, runtime, certification, rating and two genres under the picture. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Seerr title page.** A title that can be requested shows one wide **Request** button under the picture that opens the request page as before; a title that cannot be requested shows no button there, its state staying in the section below; a 4K variant keeps its own button lower down. Seerr shows no logo and no rating. A title with no backdrop, or artwork off, opens with the title in large letters on a plain panel. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ]. 320 dp: [ ].

## Calm library tiles and quiet old data (discovery-first slice 10): device checklist

All 2 steps below are unchecked. On a phone, with a release build of the tagged commit, a Sonarr or Radarr library that has titles with no file, downloading and downloaded, and the server stopped for the second step.

- [ ] **A tile with no file is not red.** Open a library with titles that have no file: no tile has a red or coloured fill or side bar. Each poster carries a small chip with an icon and the word (Missing, Downloading, Downloaded and the rest), the icon coloured red, purple or green and the word in light text, readable over a bright poster too. The grid has no state line under the poster; list and overview rows keep theirs. Posters are larger than before, and with third-party artwork off every tile shows the title in type. Tiles in a row are the same height at the largest text. Themes: [ ], [ ], [ ]. TalkBack: [ ] ("Alien, 1979, Missing, button"; the chip is not read twice). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Old or failed library data is quiet.** Stop the server and pull to refresh a library that was read before: the list stays, with a dim dot and "Read at 20:04" (or the day and time) above it, the failure in words ("The server did not answer") with a muted cloud icon and a Retry button, and no grey strip, no progress bar and no red. Retry reads again and the failure goes. With nothing saved, the failure says what happened with Retry and no red icon. While a saved library is read again, only the stamp shows. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the stamp reads "Last read at 20:04"; Retry is reachable by swiping). 200%: [ ]. 300%: [ ]. 320 dp: [ ].

## Trouble notifications off once (discovery-first): device checklist

- [ ] **Trouble switches go off once, content stays.** On a build from before this change, turn on "Download failed or needs attention", the health switch and (Seerr) failed requests for a service, and "Item imported", then update over it. Open Settings, Notifications: the three trouble switches under "Service health" are off for every service and "Item imported" is still on, with no message about it. Turn one trouble switch back on, close the app and open it again: it stays on. Restore a backup file made before the update: the content switches come back as they were and the three trouble switches stay off.

## Dark by default (discovery-first): device checklist

- [ ] **Dark on a light phone, light still choosable.** On a fresh install with the phone set to its light theme, the app opens in the dark theme, including Settings. Settings, Theme offers Follow system, Light, Dark and the True black switch with Dark selected; Light turns the whole app light at once and Follow system follows the phone. After an update over an install that had Follow system stored, the app still follows the phone. TalkBack: [ ].

## Music page leads with rails (#834): device checklist

All 2 steps below are unchecked. On a phone, with a release build of the tagged commit, a Lidarr with albums imported in the last week and one imported ten days ago, albums that come out in the next two weeks, one download stuck as import blocked, and the server stopped for the second step.

- [ ] **New for you and Coming soon come first, and no Needs attention.** Open the Lidarr service page: the first block is New for you, a row of square covers 104 dp wide (128 dp on a tablet) with the day under each title and a small chip in the corner of each cover with an icon and the word Downloaded (the icon green); Coming soon follows with the next releases, each chip saying Unreleased, Missing or Downloaded with its icon. Then Downloading now (only while something downloads), the red Missing shelf with its Search button, This week and Your music. There is no Needs attention block and the stuck download is not on the page; it is under Service health in Settings. A tap on a cover opens the album, See all opens the library and the calendar. A row with nothing in it is not shown and no line says nothing is there. With third-party artwork off every cover is a tile with the title in type. Themes: [ ], [ ], [ ]. TalkBack: [ ] ("Air - Moon Safari, Downloaded, Today, 1 of 2, button"; the heading reads "New for you, 2 titles"). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Old or failed reads say so quietly.** Stop the server and pull to refresh the page: the rows read before stay, with a dim dot and "Read at 20:04" under the heading and a Retry button, and no red strip. With nothing read before, the heading stays with the failure in words and Retry, and no covers. While a row is being read for the first time, a progress bar says it is loading. Retry reads again. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the stamp reads "Last read at 20:04"; Retry says which service). 200%: [ ]. 300%: [ ]. 320 dp: [ ].

## Books shelf is the default (#840): device checklist

All 2 steps below are unchecked. On a phone, with a release build of the tagged commit, a Readarr or Bookshelf with an author who has books missing, downloading and downloaded, one book in a series, a fresh install (nothing saved) and a second profile that chose rows before the update.

- [ ] **An author opens as a shelf of covers with the state in a corner.** Open an author on a fresh install: the books are covers two to a row at 320 dp, each with a small chip in the bottom corner (icon in red, purple or green, and the word), the title in two lines and the place in the series ("2 of 5") under the cover. At 130% text and above the chip keeps its icon and the word is written under the cover. The chip is small and never hides the cover. Missing, Monitored and Unmonitored still filter the shelf. A long press on a cover, or its three-dot button, offers Monitor and Search; a long press that lands on the state chip itself must still open the menu, not only show the word as a tooltip. **List** switches to rows and the choice stays after the app is closed; a profile that chose rows before the update still opens rows. Themes: [ ], [ ], [ ]. TalkBack: [ ] ("Book 3, Author, 2012, Missing, button"; the chip is not read twice; long press offers the menu). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Artwork off and old data.** Turn third-party artwork off: every cover is the plain placeholder with the title, and no picture is requested. Stop the server and pull to refresh: the shelf stays, the page says its data may be old as before, and the long press and the menu are off until it reads again. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ]. 320 dp: [ ].

## Album page: cover, one action, tracks (#832): device checklist

All 2 steps below are unchecked. On a phone, with a release build of the tagged commit, a Lidarr with one album that is missing, one that is downloading, one that is on disk as FLAC and one that is not out yet, and third-party artwork switched on and off.

- [ ] **The album opens with its cover, one action and the tracks.** Open each of the four albums at 320 dp, on a phone held upright: a square cover about 60% of the width with a faint blurred copy of it behind, the title, the type and year, the artist as a button that opens the artist, and ONE line or button: **Search for it** (filled, red Missing chip beside the artist) for the missing album, "Downloading" with its icon for the one in the queue, "Downloaded, FLAC" with a check for the one on disk, "Comes out Mar 5" for the one not out; at least the first two tracks are on the first screen, each row a number, the title, the length and a small state icon. Search for it asks no question and sends one album search; the toast says the server took it. A tap on a track with a file opens its file card with Change quality and Delete in place, a second tap closes it, and no card is drawn before. Under the tracks: Files, the monitor switch, **Search automatically** (present for all four albums, one album search), Interactive search, the overview, Details, edition and links. With third-party artwork off the cover is a plain placeholder. Themes: [ ], [ ], [ ]. TalkBack: [ ] (a track reads "1. Song 1, 4:42, Downloaded", "button, collapsed, shows or hides the file"; the state is spoken, not only coloured). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Old data does not offer the search.** Stop the server and reopen an album that was saved: the page says it is saved data, **Search for it** is greyed and sends nothing, the tracks stay readable, and the file cards cannot change a quality or delete a file. Restart the server and pull to refresh: the button works again. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ]. 320 dp: [ ].

## Readarr author page opens on a picture (#838): device checklist

All 2 steps below are unchecked. On a phone, with a release build of the tagged commit, a Readarr or Bookshelf with an author that has only a portrait, one with fanart, one with every book on disk and one being downloaded, and the server stopped for the second step.

- [ ] **A picture, the name, one action and the books.** Open an author with a portrait and no fanart: the portrait is blurred behind a dark band that carries the name, the portrait sits beside a line such as "50 books · 3 series", and under the picture is one action: Search for missing books (a button), "Downloading 2 books" (words with the purple icon) or "You have all 50 books" (words with the green icon). The Books heading and the first covers are below it, before Details, the monitor switch, Interactive search and the links, which come after the books. Search for missing books asks the server for the author search and says it was accepted. With third-party artwork off the header is a plain panel with the name in type and no picture is loaded. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the name is a heading, the action is read right after it). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Old data cannot start a search.** Stop the server and pull to refresh the author: the page stays with the old facts, the age of the data is said, and Search for missing books is disabled. Start the server and refresh: it is enabled again. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ]. 320 dp: [ ].

## Artist page opens on a backdrop with one action (#831): device checklist

All 2 steps below are unchecked. On a phone, with a release build of the tagged commit, a Lidarr with an artist that has fanart and albums missing, one that is complete, one that is downloading, one with no fanart, and the server stopped for the second step.

- [ ] **The picture, the name and one action come first, then the albums.** Open the artist with fanart: the picture runs across the top under a dark fade with the name over its lower part, then one line (type, genres, year of the latest album), the size on disk and the rating, then one wide button, Search for missing albums, which asks first and starts the search. The covers of the albums come next, newest first; the monitor switch, Interactive search, the biography (three lines and More), Details, links, history and the next and previous artist are below them. A complete artist says Up to date with a green check and a downloading one says Downloading N albums, neither a button. An artist with no fanart, or with third-party artwork off, opens on a dark panel with the name in type, not a gap, and no picture is requested. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the name is read first as a heading, then the facts, then the button). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Old data says so.** Stop the server and pull to refresh: the page stays, the status reads "Up to date, as last read" (or "Downloading, as last read"), the search button is greyed out, and the stale line is shown as before. Start the server and refresh: the plain words and the active button return. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ]. 320 dp: [ ].

## Discover tab with poster rails (discovery-first slice 9): device checklist

All 4 steps below are unchecked. On a phone, with a release build of the tagged commit, a profile with a Seerr (or Jellyseerr) and a Sonarr and a Radarr, one account that approves requests with two requests waiting, one account that may only request and one that may not request, and third-party artwork switched on and off.

- [ ] **Discover is a place at the bottom and opens on posters.** Tap Discover at the bottom: Browse opens on a search field and rows headed Trending, Popular movies, Popular series, Upcoming movies and Upcoming series, then tiles for movie genres, series genres, studios and networks. A row scrolls smoothly and part of the next poster shows at the edge; rows below the screen fill in as you scroll to them. Each poster has its title, its kind and year (on the upcoming rows the day it comes out), and a chip with an icon and a word where Seerr knows more: Available, Partly available or Requested. Tap a poster: the title page opens with its Request button (one button, as before). **See all** opens the Seerr list of that row. A tile opens the list of that genre, studio or network. Tap the search field: search opens. Themes: [ ], [ ], [ ]. TalkBack: [ ] ("Dune, Movie, 2021, Available, 1 of 20, button"; each heading reads "Trending, 20 titles"; the tiles read their name as buttons). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Old or failed rows say so quietly.** Stop Seerr and pull to refresh: rows read before keep their posters with a dim dot and "Read at 20:04" and nothing turns red; a row that was never read says "Could not read Trending" with the reason and Retry. Start Seerr and tap Retry: the row fills. While a row is read for the first time, grey blocks stand in. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the stamp reads "Last read at 20:04"; Retry names the row). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Requests waiting are not lost.** As the account that approves: a quiet line at the top of Browse says "2 requests are waiting for your approval" (no orange, no warning icon) and opens the waiting list; the Requests tab shows the same sentence under the service name; approve one and come back: the number is 1. Stop Seerr and pull to refresh: the line says "Could not check for requests waiting for approval" with Retry (and "Read at" with the time and the older number when one was read before), never silence; start Seerr and Retry: the number returns. As the account that may only request: no such line, the Requests tab is there. As the account that may not request: no Requests tab, no Request button on any poster, and the rows still browse. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Artwork off.** With third-party artwork off, open Discover: not one poster picture is asked for (watch the traffic) and each poster is a plain tile with the title in type, the chips and words unchanged. Dates: with the phone set to a time zone far east and far west of the server, a title that comes out tomorrow says Tomorrow around midnight and never the day before or after. Themes: [ ], [ ], [ ].

## Home hero and what to watch tonight (discovery-first slice 7): device checklist

All 3 steps below are unchecked. On a phone, with a release build of the tagged commit, a Sonarr and a Radarr with fanart, an episode that airs today and is downloaded, one that airs today and is not, a film imported today and one imported yesterday, one service switched off at its port, and third-party artwork switched on and off.

- [ ] **One title leads Home, with its true reason and one action.** Open Home: under the quiet lines, if any, a wide picture of one title runs across the top under a dark fade with the title over its lower part, one line saying why ("New episode, downloaded", "Arrived today", "Airs tonight at 20:30, not downloaded yet" before the time, "Aired earlier today, not downloaded yet" after it), a wide **Open title** button and a **More picks** button. Open title opens the page of that title. The same title shows again after leaving and coming back, unless something new arrived; a title that is not downloaded never says it is. The rows and **Your services** are below, unchanged. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **What to watch tonight.** Tap **More picks**: a sheet lists up to six titles with a small poster, why, and Downloaded or Not downloaded yet in words with an icon. **Downloaded only** is on; switch it off and the titles that are not downloaded appear. **Movies** and **Series** narrow the list; **Something else** moves to the next title. With nothing to list the sheet says "Nothing new arrived this week" and offers **Show everything** and, where Discover exists, **Look in Discover**. Tap a title to open its page. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Old data, no artwork, no invented pick.** Stop a server and pull to refresh: the picture stays with "Read at" and the time under it. With every service stopped and nothing read before, there is no picture and no pick, only "Could not read what to show". With third-party artwork off no picture is asked for (watch the traffic) and the title stands on a plain dark block. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ]. 320 dp: [ ].

## Readarr book page: cover, one action, series strip (#839): device checklist

All 2 steps below are unchecked. On a phone, with a release build of the tagged commit, a Readarr or Bookshelf with one book that is missing, one being downloaded, one on disk as EPUB and one not out yet, the first of a series of at least three, and third-party artwork switched on and off.

- [ ] **The book opens with its cover, one action and the series.** Open each of the four books at 320 dp, held upright: a portrait cover about half the width with a faint blurred copy behind it, the title, the year and page count, the author as a button that opens the author, and ONE line or button: **Search for it** (filled, red Missing chip beside the author) for the missing book, "Downloading" with its icon for the one in the queue, "On your shelf, EPUB" with a check for the one on disk, "Out Mar 5" for the one not out. For a book of a series the heading of the series strip and its first cover are on the first screen; the missing book of the series has a **Search** button under its cover that asks first and sends one book search. The overview is cut at four lines with More. Under it: the monitor switch, **Search automatically** (present for all four books), Interactive search, Details, links, then the files with their cards and delete, the history and the editions. With third-party artwork off the cover is a plain placeholder. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the title is a heading, the action is read right after the author; a series tile reads its place, title and state, and its button reads "Search for" and the title). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Old data does not offer the search.** Stop the server and reopen a book that was saved: the page says it is saved data, **Search for it** and **Search automatically** are greyed and send nothing, and the Search buttons under the series covers are gone. Restart the server and pull to refresh: they work again. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ]. 320 dp: [ ].

## Album covers with a corner badge (#833): device checklist

All 2 steps below are unchecked. On a phone, with a release build of the tagged commit, a Lidarr artist with albums that are missing, partly downloaded and downloaded, one unmonitored, and the server stopped for the second step.

- [ ] **The wall is calm.** Open an artist: the albums are square covers, two columns at 320 dp, each with a small round badge in the corner holding only an icon (red missing, amber partly downloaded, green downloaded), the title and the year under the cover and nothing else, and no coloured side bar; a thin bar of the tracks on disk shows on the partly downloaded cover only. Missing and unmonitored albums are on the wall and the filter chips still narrow it. Long press a cover, or tap the small round menu button in its other corner: Monitor and Search are offered, the button is 48 dp to hit, and Search asks first. At 130% text and above the state word is written under the cover. With third-party artwork off every cover is a tile with the title in type. Themes: [ ], [ ], [ ]. TalkBack: [ ] ("First, Album, 1997, Partly downloaded, 3 of 11 tracks, button"; the badge is not read twice). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **A saved copy is quiet and cannot be changed.** Stop the server and pull to refresh the artist: the wall stays, the page says the data is saved, the menu button is dimmed and a long press on a cover offers nothing; a tap still opens the album. With the albums unreadable and nothing saved, the heading stays with the failure in words and Retry, and no covers. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ]. 320 dp: [ ].

## Discover books from the Readarr library (#843): device checklist

All 2 steps below are unchecked. On a phone, with a release build of the tagged commit, a Readarr or Bookshelf with a series of which books 1 and 2 are on disk and book 3 is missing, a series whose next book is not monitored, a book of the last 90 days that is not monitored, a book out in a month, books with genres, and no Seerr in the profile.

- [ ] **The rows come from the library.** Open the Readarr page and tap Discover books: Next in your series shows book 3 with the word Missing and a Search button (one tap sends one search and says the server took it), the next book that is not monitored shows Monitor, the book of the last 90 days shows under New from your authors with Monitor (after it, the book leaves the row), Coming soon shows the book out next month, and By genre shows chips with counts; a chip opens a grid of those books and a second tap closes it. A series with no order given by Readarr, or whose next book Readarr does not list, shows nothing. A row with nothing in it is not shown. The search field opens the search that adds with the typed words. With third-party artwork off every cover is a tile with the title in type. Themes: [ ], [ ], [ ]. TalkBack: [ ] ("Wayfarers Three, Missing, Book 3 of Wayfarers, 1 of 2, button"; the heading reads "Next in your series, 2 titles"; Search says which book). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **A big library and a saved copy say so.** With more than 12 authors that have a series book on disk, the note under Next in your series says how many authors it looked at; stop Readarr and pull to refresh: the rows stay with a dim dot and "Read at", the failure in words and Retry. With the server stopped and nothing saved, the screen says the books could not be read, with Retry and no covers. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the stamp reads "Last read at 20:04"). 200%: [ ]. 300%: [ ]. 320 dp: [ ].

## Discover music from your own Lidarr (#836): device checklist

All 2 steps below are unchecked. On a phone, with a release build of the tagged commit, a Lidarr with artists that have genres (one with none), albums not monitored of a monitored artist, one artist that is not monitored, and the server stopped for the second step.

- [ ] **Genres and more from artists you follow.** On the Lidarr page open **Discover music**: a search field at the top that opens the search for adding an artist; Coming soon and New for you as on the Lidarr page; By genre chips, each 48 dp tall and wrapping a long genre at large text, with the artist with no genre in none of them; a chip opens that genre's artists with its state (icon and word, for example Downloaded) on each. More from artists you follow shows square covers, newest first, each with a Not monitored chip and a Monitor button under it: one tap monitors the album, a message says so and the cover leaves the rail; with the server stopped the tap says why and the cover stays. A rail with nothing in it is not shown and no line says nothing is there. With third-party artwork off every cover is a tile with the title in type. Themes: [ ], [ ], [ ]. TalkBack: [ ] (a chip reads "Electronic, 3 artists, button"; the Monitor button names its album). 200%: [ ]. 300%: [ ]. 320 dp: [ ]. The release day under a cover is the one Lidarr shows, with the phone set to a zone west and to a zone east of UTC: [ ], [ ].
- [ ] **Old or failed reads say so.** Stop the server and pull to refresh: the genres stay with a dim dot and "Read at 20:04", a line that the artists could not be read again and a Retry button; with nothing saved the genres give the failure in words and Retry, and More from artists you follow is not shown. A failed read of the albums gives the failure in words and Retry. Retry reads again. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the stamp reads "Last read at 20:04"; each Retry says what it retries). 200%: [ ]. 300%: [ ]. 320 dp: [ ].

## Readarr failed and old reads are quiet (#844): device checklist

All 2 steps below are unchecked. On a phone, with a release build of the tagged commit, a Readarr or Bookshelf with an author that has books and a series, one book with a file and in a series, a server that can be stopped, and a way to make only the books, the series, the files or the history read fail (for example a reverse proxy that refuses one path).

- [ ] **A failed section says so once, gently.** Make only the books read fail and open the author: the Books heading stays with one muted line (a cloud icon when the server did not answer, a lock when the key is refused, a stop sign when the account may not read it, an info mark otherwise) giving the failure in words, and a text button "Retry books" that is at least 48 dp high; nothing is red and no error block fills the page. Do the same for By series ("The series could not be loaded."), the files of a book, the history of an author and of a book, and the series strip of a book. Retry reads again and the line goes. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the line is read when it appears, once; Retry says what it reads again). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Old data shows a dim dot and "Read at".** Open an author and a book, stop the server and pull to refresh: the page stays, a dim dot and "Read at 20:04" sit under the app bar with "Changes and searches wait until this is read again.", the reason in muted words and Retry; there is no filled strip and no history icon. Search for missing books, Search for it, the monitor switch and the menu stay off until a read works. Restart the server and tap Retry: the dot and the lines go. With third-party artwork off no picture is asked for. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the stamp reads "Last read at 20:04" and is not announced again). 200%: [ ]. 300%: [ ]. 320 dp: [ ].

## How to run them

On NixOS or x86_64 Linux, from the repository root, in
`NIXPKGS_ACCEPT_ANDROID_SDK_LICENSE=1 nix-shell --arg withEmulator true`. Everything written goes
under `build/`, which git ignores. The scripts are in `tool/release_gate/`. A local build keeps
Flutter's file names (`app-<abi>-release.apk`); the files of a release after v0.5.0-beta.1 are named
`arr-client-<tag>-<sha>-<abi>.apk` (see [CONTRIBUTING.md](../CONTRIBUTING.md#releases)).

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
