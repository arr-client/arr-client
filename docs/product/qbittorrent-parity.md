# qBittorrent parity: what qBittorrent does, what the app does, what is left

Status: product owner reading of `main` at bfd5df28 (2026-12-10). Nothing was run for the reading itself, on a device or against a server, and qBittorrent was not built or started: every row was checked by locating the code, and the test that covers it where there is one. Where a row says Done, the files named were found; the tests run against fixtures of qBittorrent 4.4.5, 5.1.4 and 5.3.1 (`packages/modules/qbittorrent/test/fixtures`), not against a phone and not against a real server during this audit.

## 1. How this was made

- Upstream read: the WebUI API documentation of [qBittorrent](https://github.com/qbittorrent/qBittorrent/wiki) for 5.0 (`WebUI-API-(qBittorrent-5.0).md`, cited below as W5, with line numbers) and for 4.1 (W4), the `WebAPI_Changelog.md` of master, and the source at the tags release-5.1.4 and release-4.4.5: `src/webui/webapplication.cpp`, `src/webui/api/{torrentscontroller,synccontroller,transfercontroller,appcontroller}.cpp`. The files were fetched as untrusted text into a scratch directory and only read. 4.4.5 is the module's minimum (`minimumVersion: '4.4'`), 5.3.1 its tested version; 5.1.4 stands for the 5.x command names.
- Source read here: `packages/modules/qbittorrent` (module, API, session handler, adapters, contract tests, fixtures, allow-list), `packages/core` (request bodies, session), `apps/arr_client` (queue progress slot and lines, module list), `docs/` (wiki Queue-and-downloads, service tiles, state colours, supported versions, verification matrix, release checks, reverse proxies) and `specs/001-arr-companion-app` (FR-030, FR-031, "Out of Scope for 1.0") and the constitution.
- The format and the status words are those of [bazarr-parity.md](bazarr-parity.md): Done (the code on `main` delivers the row), Partial (some of it is on `main`; the Note says what is not), Missing (nothing on `main`), Out of scope (a product rule or an owner decision; the Note cites it).
- Rule for scope: qBittorrent is read only. FR-031 ("The app MUST NOT change anything in a download client") stays. The spec's "Out of Scope for 1.0" bullet reads "Managing downloads in a download client (add, pause, delete, limits, browsing its list), and opening magnet, torrent or NZB files"; the owner decision of 2026-12-11 (`docs/decisions/2026-12-11-qbittorrent-read-only-screens.md`) takes browsing the list in, read only, and keeps managing downloads and opening magnet, torrent or NZB files out. So every write is Out of scope by owner decision, with its API evidence kept in the row. Other product rules: no path editing and no moving of files, no iCal, no change to qBittorrent's own configuration. My own choices are marked "own choice" in the Note.
- Every Missing and Partial row names the story that carries it (opened with this document).

## 2. Summary

| Status | Rows |
|---|---|
| Done | 17 |
| Partial | 3 |
| Missing | 8 |
| Out of scope | 30 |
| Total | 58 |

Left, in order of priority:

- Left (P1): #575 the real-server round (read only, 4.4 and 5.x) with release notes, wiki, matrix and device checklist.
- Left (P2): #577 torrent screen (details, files, trackers; read only, redacted), #578 service page and Home tile with speeds, counts and health. The torrent list board (#576, with `sync/maindata` and `rid`) is done.
- Left (P3): #587 notification for a finished or errored torrent (read only; owner may still decline), #588 system pages (versions, build, log; redacted).
- Decided out: every write (decision of 2026-12-11; stories #572, #573, #574, #579 to #586 and #589 closed).
- Already there: the torrent list board (read only, coloured by state, with search, filters, sort and an incremental `sync/maindata` read), connection with user name and password or an API key, the version check (4.4 up to newer than tested), the failure classes (wrong password, ban, host name refused, proxy page), the session cookie under any name, the progress, speed, time left and state of a torrent in a Sonarr or Radarr queue row, hashes of version 1 and 2, and an allow-list of exactly the reads and the login.

## 3. What qBittorrent is, for the app

- A BitTorrent client with a web interface and a JSON API under `/api/v2/APIName/methodName` (W5 line 129). The service the Sonarr, Radarr, Lidarr and Readarr download clients point to; their queue rows already say what qBittorrent reports.
- Authentication: a user name and password through `POST auth/login` giving a session cookie (named `SID` by default on 4.4 and 5.0, `QBT_SID_<port>` on some versions, W5 lines 139-175; `webapplication.cpp` 4.4 line 66, 5.x line 73), or from 5.2 an API key as `Authorization: Bearer` (API key endpoints in changelog 2.14.1, #23212 and #23388; a wrong key answers 401 with a Bearer challenge from 2.17.0, #25210). Login answers 200 `Ok.` or `Fails.` before 5.2.0 and 204 or 401 from it; 403 means the address is banned (W5 lines 148-153). A write with an expired session is refused with 403 (`webapplication.cpp` 5.x line 327).
- CSRF and host header: with the checks on (the default), a request with an `Origin` or `Referer` of another host answers 401, and so does a `Host` that is not in the allowed list; a request with neither header is permitted (`webapplication.cpp` 5.x lines 619-622, 786-835; 4.4 lines 524-527, 660-720). The app sends neither header; a proxy that adds one for a different host is the usual cause of a 401.
- Methods: GET or POST by default; 405 to a wrong one from 4.4.4 (W5 line 129; `webapplication.cpp` 5.x lines 340-352). All writes the app uses are POST.
- The reads the app uses: `app/version`, `sync/maindata` (with `rid`; the Torrents board and the queue rows). Allow-listed but unused: `app/webapiVersion`. Reads it does not use: `torrents/info`, `transfer/info`, `transfer/speedLimitsMode`, `transfer/downloadLimit` and `uploadLimit`, `torrents/properties`, `files`, `trackers`, `categories`, `tags`, `app/buildInfo`, `log/main`.
- The writes qBittorrent offers (none is made by the app; out of scope by owner decision, listed for the evidence): `torrents/stop` and `start` (5.x) or `pause` and `resume` (4.4), `torrents/delete` with `deleteFiles`, `torrents/add` (multipart; links or files), `torrents/setCategory`, `addTags` and `removeTags`, `transfer/setDownloadLimit` and `setUploadLimit`, `transfer/toggleSpeedLimitsMode`, `torrents/setDownloadLimit` and `setUploadLimit`, `torrents/filePrio`, `torrents/addTrackers`, `removeTrackers`, `editTracker`, `reannounce`, `recheck`, `setForceStart`, the queue priorities, `toggleSequentialDownload`, `toggleFirstLastPiecePrio`, `setShareLimits`.
- Writes the app must not make (the decision of 2026-12-11 covers every write; this list names the ones the product rules forbid on their own): `torrents/setLocation`, `renameFile`, `renameFolder`, `rename`, `setSavePath`, `setDownloadPath`, `setAutoManagement`, `app/setPreferences`, `app/shutdown`, `torrents/createCategory`, `editCategory` and `removeCategories` (they carry a save path; owner decision), `torrents/addPeers`, `transfer/banPeers`, `rss/*`, `search/*`, `torrentcreator/*`, `app/setCookies`, `torrents/downloadFile`.
- Differences between 4.4 and 5.x that the reads must carry (#576): the states `pausedDL` and `pausedUP` became `stoppedDL` and `stoppedUP`; the list filters `paused` and `resumed` became `stopped` and `running` (4.4 `torrentscontroller.cpp` line 249; 5.x line 328), so the app filters on the phone from `state`; `torrents/info` has `isPrivate` from 5.0 and `error` text from WebAPI 2.17.0; `sync/maindata` with `rid` answers `full_update` when the `rid` is not the last one. For the record, the writes differ too and stay unused: `pause` and `resume` became `stop` and `start` (4.4 lines 858, 866; 5.x lines 1046, 1054; the 5.x file has no `pause`), `paused` became `stopped` when adding (4.4 line 648; 5.x line 820), `setSpeedLimitsMode` is 5.x only, and the add answer changed from `Ok.` or `Fails.` in a 200 to 200, 202 and 409 from 5.2 (W5 lines 1920-1927; 415 for an invalid file is older).
- Traps for truthful writes: a write to a hash the server does not know answers 200 and does nothing (5.x `torrentscontroller.cpp` lines 142-160); adding answers 200 `Fails.` for a duplicate or a bad link on 4.4 and 5.0 to 5.1 (5.x lines 903-905); `toggle*` calls repeat as a cancel; `deleteFiles` must be sent explicitly; `all` is accepted for hashes and is never sent by the app.
- Secrets and sensitive text: tracker URLs and magnet links carry the user's passkey; `save_path`, `content_path` and file names are paths; the log names client addresses; peers are other people's addresses. Every screen that shows a tracker, a link, a path or a log line redacts through the shared redactor of the Bazarr system pages (#551).

## 4. Feature by feature

### Connection and versions

| qBittorrent feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Sign in with user name and password | `POST api/v2/auth/login` as a form; the answer `Ok.` or 204 gives the cookie; stored as the session; one sign-in, then again once when the session ends (a 403). | Done | `packages/modules/qbittorrent/lib/src/api/session_handler.dart:11-33`; `test/contract/login_test.dart:37-97`; `test/contract/session_test.dart:250-300`; W5 lines 139-175 | none | Run on 4.4.5 (docs/release-checks.md rounds 2 to 4); not on 5.x by the app. |
| Session cookie of any name | The cookie name and value come from the server's `Set-Cookie` (`SID`, a port-qualified name, a renamed one), also beside a proxy's cookie. | Done | `session_handler.dart:47-63`; `login_test.dart:64-97`; W5 line 169; `webapplication.cpp` 4.4 line 66, 5.x line 73 | none | |
| API key | Bearer token from 5.2; a wrong key is `AuthFailed`; refused together with basic authentication on the form. | Done | `lib/qbittorrent_module.dart:22-26`; `test/contract/session_test.dart:303-365`; changelog 2.14.1 (#23212, #23388: the key endpoints) and 2.17.0 (#25210: 401 with a `WWW-Authenticate: Bearer` challenge for a wrong key) | none | Fixtures only; no real 5.2 or later server with a key was run (#575). |
| Failure classes of a sign-in | Wrong password (`Fails.` and 401 from 5.2), banned address (403), proxy page, wrong service, missing cookie, no answer, each worded; the 401 names the host-name cause. | Done | `session_handler.dart:35-62`; `login_test.dart:99-181`; `lib/src/l10n/qbittorrent_en.arb`; fixtures `login_wrong.txt`, `login_banned.txt`, `host_rejected.txt` | none | |
| Host name and CSRF refusals | A 401 on a read says it may be the host name or port; basic authentication in front is explained for 5.2 and later. | Done | `qbittorrent_api.dart:30-40`; `probe_test.dart:198-226`; `docs/user/reverse-proxies.md:24-30` | none | Reads only; a write refused by a proxy's Origin header is part of #572. |
| Minimum 4.4, newer than tested | `app/version` parsed; older refused, newer allowed with a notice, release candidates accepted, an empty answer is not a version. | Done | `lib/src/adapters/probe.dart:11-50`; `probe_test.dart:60-135`; fixtures 4.4.5, 5.1.4, 5.3.1 | none | Tested 5.3.1. Run on 4.4.5. Versions 4.5 to 5.0 and 5.1 to 5.2 by a real server: not run (#575). |
| Web API version | `app/webapiVersion` is in the allow-list and fixtures but is never read. | Out of scope | `test/allow_list.dart:11`; `fixtures/*/app_webapi_version.txt` | none | Own choice: the board maps the state names of both versions (`pausedDL` and `stoppedDL`) from the state itself, so the number is not needed. |
| Contract fixtures of a real server | Fixtures of 4.4.5, 5.1.4 and 5.3.1 for the version, the Web API version, login ok, wrong, banned, host rejected and forbidden; of 4.4.5 and 5.3.1 for `sync/maindata` (the first answer, a partial answer with a removed torrent, an answer to a wrong `rid`). | Done | `packages/modules/qbittorrent/test/fixtures`; `test/contract/maindata_test.dart`; `test/contract/progress_test.dart` | none | No fixture of any write, of `transfer/info`, files, trackers, categories or a 5.2 add answer; none of `maindata` from 5.1.4 (the session tests read the 5.3.1 one for it). The list `torrents/info` fixtures were replaced by the `maindata` ones. |
| Real-server round, release notes, wiki, device checklist | Sign-in and queue progress on 4.4.5 by the app (rounds 2 to 4); nothing for qBittorrent's own screens. | Partial | `docs/verification-matrix.md:47`; `docs/user/supported-versions.md:29,162-163`; `docs/release-checks.md` (qBittorrent 4.4.5 rows) | #575 | Matrix says Partly verified. |

### Progress in the queue of the library services

| qBittorrent feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Progress, speed, time left and state of a matching torrent | The queue row and detail of Sonarr, Radarr, Lidarr and Readarr show "qBittorrent: 56% - Downloading, 138 KiB/s, under 1 min"; one read of every torrent. | Done | `lib/src/adapters/progress.dart:21-69`; `apps/arr_client/lib/app/slots/download_progress_slot.dart`; `features/activity/queue/client_progress_lines.dart`; `test/contract/progress_test.dart:164-210`; `docs/wiki/Queue-and-downloads.md:10-12` | none | Run on 4.4.5. |
| Torrent states mapped | Downloading and metadata, stalled, queued, paused and stopped, completed (queued, paused or stopped after finishing: "Completed, queued", "Completed, paused", "Completed, stopped"), seeding (uploading and forced; stalled reads "Seeding, idle"), checking, allocating and moving, error and missing files; names of 4.4 and 5.x both; a state the app does not know is shown by name. | Done | `lib/src/models/torrent.dart`; `progress.dart`; `test/widget/torrents_board_test.dart`; `progress_test.dart`; W5 lines 1296-1316 | none | The queue rows keep their coarser words (`pausedUP` and `stoppedUP` read as Completed there). |
| Hashes of version 1 and 2 | The version 2 and the version 1 hash of a hybrid are both kept to match a queue entry. | Done | `progress.dart:42-55`; `progress_test.dart:131-162` | none | |
| Cheap read for the queue | One `sync/maindata` read with a kept `rid` serves the torrent board and the queue rows of the library services: one request per poll, and only what changed after the first answer. | Done | `lib/src/adapters/torrent_feed.dart`; `lib/src/adapters/progress.dart`; `test/contract/maindata_test.dart`; `test/contract/progress_test.dart` | none | Recorded answers of 4.4.5 and 5.3.1 (`maindata_full.json`, `maindata_partial.json`, `maindata_wrong_rid.json`). Past about 40000 torrents the first answer is over the 64 MiB limit of the shared client and the read fails as unreadable. |
| Error reason of a torrent | `error` and `missingFiles` read as Error and Missing files; the reason text (WebAPI 2.17.0) is shown when the server sends it, cut to 160 characters and redacted of addresses and paths. | Done | `lib/src/models/torrent.dart`; `lib/src/models/torrent_error_text.dart`; `test/widget/torrents_board_test.dart` | none | Neither 4.4.5 nor 5.3.1 sent an `error` text for a torrent in the error state; the redaction is tested with a made-up reason. |

### Reading qBittorrent

| qBittorrent feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| List of torrents with name, size, ratio, speeds, category, tags | A Torrents screen from the qBittorrent service page: rows tinted and badged in words and icons, progress bar with percent, speeds, time left, size, ratio, seeds and peers, added day, category and tags; read only. | Done | `lib/src/screens/torrents_screen.dart`; `torrent_row.dart`; `torrent_look.dart`; `test/widget/torrents_board_test.dart`; W5 lines 1212-1292 | none | Names are shown; trackers, links and paths are never read into the model. Run against recorded answers only, not by the app on a real server (#575). |
| Filter, sort, name search | Summary chips (All, Downloading, Completed, Paused or stopped, Stalled, Error) with counts, sort by name, added, progress, speed and size, a name box with accent and case folding, filters by category and tag; sort and filters kept. | Done | `lib/src/models/torrent_view.dart`; `lib/src/screens/torrent_controllers.dart`; `test/widget/torrents_board_test.dart` | none | Filtering is on the phone from the state, so 4.4 `paused` and 5.x `stopped` need no server filter. |
| Incremental sync with `rid` | `sync/maindata?rid=N` with the last `rid` kept, partial answers merged field by field, removed torrents dropped, `full_update` replacing the list, a rid that went back read again from 0, a failed or unreadable answer followed by a read from 0. | Done | `lib/src/models/torrent_store.dart`; `lib/src/adapters/torrent_feed.dart`; `test/contract/maindata_test.dart`; W5 lines 957-1006; `synccontroller.cpp` 5.x lines 355-382, 492-500 | none | Tested at 100000 torrents. Recorded on 4.4.5 and 5.3.1. A server restart was not run; a wrong `rid` was (the same `full_update` answer). |
| Torrent details (properties) | Not offered. | Missing | `torrents/properties` W5 lines 1350-1452 | #577 | |
| Files of a torrent, progress and priority | Not offered. | Missing | `torrents/files` W5 lines 1550-1611 | #577 | |
| Trackers of a torrent, status | Not offered. | Missing | `torrents/trackers` W5 lines 1454-1510 | #577 | The URL can carry a passkey: redacted. |
| Categories and tags, read | The `category` and `tags` of each torrent are chips on the row and choices that filter; no change to them (out of scope). | Done | `torrent_row.dart`; `torrents_screen.dart`; `torrent_store.dart` | none | Taken from the torrents themselves, so a category with no torrent is not listed. |
| Global speeds, limits, connection status | Not read. | Missing | `transfer/info` W5 lines 1038-1096; `transfercontroller.cpp` 5.x lines 66-88 | #578 | |
| Free disk space | Not read; no `DiskSpace` provider. | Missing | `sync/maindata` `server_state.free_space_on_disk`, `synccontroller.cpp` lines 87, 460 | #578 | Free space of the default save path only. |
| Service page and Home tile | The tile shows the connection status only; no counts, no speeds, no health. | Partial | `qbittorrent_module.dart:63-67`; `docs/design/service-tiles.md:47-48` | #578 | |
| Health (disconnected, firewalled, errored torrents) | No `HealthProvider`. | Missing | `transfer/info` `connection_status` W5 lines 1066-1076 | #578 | |
| Version, build and log, redacted | Version only (probe). | Missing | `app/buildInfo` W5 line 227; `log/main` W5 line 786 | #588 | Logs carry client addresses and paths. |

### Writing to qBittorrent (out of scope by owner decision of 2026-12-11)

| qBittorrent feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Write foundation: decision, version names, read-back, allow-list | None: the allow-list is three reads and the login, and refuses every write; spec FR-031 forbids a write. | Out of scope | `test/allow_list.dart:8-17`; `test/contract/allow_list_test.dart:33-100`; spec FR-031; `qbittorrent_api.dart:8-31` | none | Owner decision 2026-12-11: qBittorrent stays read only (FR-031 stays); API evidence kept. |
| Pause and resume | Not offered. | Out of scope | `torrents/stop`, `start` (5.x) and `pause`, `resume` (4.4); W5 lines 1681-1727 | none | Truthful: unknown hashes answer 200. Owner decision 2026-12-11: qBittorrent stays read only (FR-031 stays); API evidence kept. |
| Remove a torrent, with or without its files | Not offered. | Out of scope | `torrents/delete`, `deleteFiles` W5 lines 1729-1758; `torrentscontroller.cpp` 5.x lines 1217-1229 | none | Deleting files must be said and cannot be undone; the app cannot see the disk. Owner decision 2026-12-11: qBittorrent stays read only (FR-031 stays); API evidence kept. |
| Add by magnet link or URL | Not offered. | Out of scope | `torrents/add` `urls` W5 lines 1808-1928 | none | `Ok.` and `Fails.` in a 200 before 5.2. Owner decision 2026-12-11: qBittorrent stays read only (FR-031 stays); API evidence kept. |
| Add from a .torrent file | Not offered; the core has no multipart body. | Out of scope | `packages/core/lib/src/network/request_body.dart:5-17`; W5 lines 1850-1880 | none | Shared with Bazarr upload (#553). Owner decision 2026-12-11: qBittorrent stays read only (FR-031 stays); API evidence kept. |
| Add with category, tags, start stopped | Not offered. | Out of scope | `torrents/add` `category`, `tags`, `paused` or `stopped` W5 lines 1890-1920 | none | Owner decision 2026-12-11: qBittorrent stays read only (FR-031 stays); API evidence kept. |
| Set a torrent's category; add and remove tags | Not offered. | Out of scope | `torrents/setCategory`, `addTags`, `removeTags` W5 lines 2326-2350, 2446-2495 | none | A category change may move files when automatic torrent management is on (to confirm in the round). Owner decision 2026-12-11: qBittorrent stays read only (FR-031 stays); API evidence kept. |
| Create, edit and remove a category | Not offered. | Out of scope | `torrents/createCategory` W5 lines 2381-2445 | none | Carries a save path; owner decision. Owner decision 2026-12-11: qBittorrent stays read only (FR-031 stays); API evidence kept. |
| Global download and upload limits | Not offered. | Out of scope | `transfer/setDownloadLimit` W5 lines 1128-1190 | none | Owner decision 2026-12-11: qBittorrent stays read only (FR-031 stays); API evidence kept. |
| Alternative speed limits on or off | Not offered. | Out of scope | `transfer/toggleSpeedLimitsMode` W5 lines 1098-1126 | none | 4.4 can only toggle: read, toggle once, read. Owner decision 2026-12-11: qBittorrent stays read only (FR-031 stays); API evidence kept. |
| Per-torrent speed limits | Not offered. | Out of scope | `torrents/setDownloadLimit` W5 lines 2168-2190 | none | Owner decision 2026-12-11: qBittorrent stays read only (FR-031 stays); API evidence kept. |
| Per-file priority, skip files | Not offered. | Out of scope | `torrents/filePrio` W5 lines 2112-2137 | none | A skipped file may leave a library import waiting. Owner decision 2026-12-11: qBittorrent stays read only (FR-031 stays); API evidence kept. |
| Add, edit and remove trackers; reannounce | Not offered. | Out of scope | `torrents/addTrackers` W5 lines 1929-1992; `reannounce` line 1784 | none | Owner decision 2026-12-11: qBittorrent stays read only (FR-031 stays); API evidence kept. |
| Recheck, force start, queue position, sequential, first and last piece | Not offered. | Out of scope | W5 lines 1760, 2012-2110, 2588-2658 | none | The toggles repeat as a cancel: read, send once, read. Owner decision 2026-12-11: qBittorrent stays read only (FR-031 stays); API evidence kept. |
| Share limits of a torrent | Not offered. | Out of scope | `torrents/setShareLimits` W5 lines 2192-2222 | none | `RemoveWithContent` is the server's own action; the app would not offer it. Owner decision 2026-12-11: qBittorrent stays read only (FR-031 stays); API evidence kept. |
| Notifications for a finished or errored torrent | None from qBittorrent. | Missing | `docs/user/notifications.md` | #587 | A read (`sync/maindata` or `torrents/info`), so kept, re-scoped read only; owner may still decline. Depends on `docs/decisions/2026-12-11-qbittorrent-read-only-screens.md`. |
| Open a magnet link or .torrent file from other apps | Not offered. | Out of scope | spec "Out of Scope for 1.0" | none | Owner decision. Owner decision 2026-12-11: qBittorrent stays read only (FR-031 stays); API evidence kept. |

### Out of scope

| qBittorrent feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Change a torrent's location, save path, download path | Not offered. | Out of scope | `torrents/setLocation` W5 line 2277; owner rule: no path editing, no moving files; decision 2026-12-05 | none | Not allow-listed, so refused as an unlisted request (`allow_list_test.dart:102` lists only reads and the login); the refusal test names add, delete, pause, resume, stop, start, setCategory, setDownloadLimit, setForceStart, recheck, setPreferences, shutdown and the API key calls, not `setLocation`. |
| Rename a file or a folder | Not offered. | Out of scope | `torrents/renameFile`, `renameFolder` W5 lines 2684-2722; owner rule | none |  |
| Save path chosen when adding | Not offered; the server's default or category folder applies. | Out of scope | `torrents/add` `savepath` W5 line 1893; owner rule | none | Held for the owner. |
| Automatic torrent management on or off | Not offered. | Out of scope | `torrents/setAutoManagement` W5 line 2564 | none | It makes qBittorrent move files: product rule. |
| qBittorrent's preferences | Not offered, not read. | Out of scope | `app/preferences`, `app/setPreferences` W5 lines 265-700; constitution principle I; FR-019; owner holds | none | Holds the web UI user name, host-header and CSRF switches, proxies and folders. |
| Shut down qBittorrent | Not offered; named in the refusal test (`allow_list_test.dart:38`). | Out of scope | `app/shutdown` W5 line 251 | none |  |
| Log out | The app keeps the session cookie itself; `auth/logout` is refused by the allow-list. | Out of scope | `allow_list_test.dart:39`; W5 line 177 | none | Own choice. |
| Rename a torrent | Not offered. | Out of scope | `torrents/rename` W5 line 2303 | none | Own choice: the library services match by name and hash. |
| Peers: list, add, ban | Not offered. | Out of scope | `sync/torrentPeers` W5 line 1008, `torrents/addPeers` line 1994, `transfer/banPeers` line 1192 | none | Other people's addresses; own choice. |
| RSS feeds and auto-download rules | Not offered. | Out of scope | W5 lines 2724-3036 | none | Configuration; own choice. |
| Search plugins and searching torrent sites | Not offered. | Out of scope | W5 lines 3037-3335 | none | Prowlarr does the searching here; own choice. |
| Torrent creator, cookies, download one file, super seeding, add as complete (`seedMode`) | Not offered. | Out of scope | `torrentcreator/*`, `app/cookies`, `torrents/downloadFile`, `toggle super seeding` W5 line 2660, `seedMode` W5 line 1899 | none | Own choice: files made, shared secrets or unchecked data. |
| Import existing | A download client has nothing to import: adding a torrent whose data is on the disk is a normal add and qBittorrent's own check. | Out of scope | owner rule: importing existing is in scope for the library services | none | Not applicable to qBittorrent. |

### Look and access

| qBittorrent feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Graphic, colourful state | The Torrents board is tinted by state: downloading and getting metadata purple, completed and seeding green, error and missing files red, stalled, queued, paused and stopped orange, checking, allocating, moving and unknown grey; each with its icon and its word. | Done | `lib/src/screens/torrent_look.dart`; `docs/design/state-colours.md`; `test/widget/torrents_board_test.dart` | none | No new colour. 320 dp at 100%, 200% and 300% text in the light, dark and true black themes by widget tests; no device. |
| Accessibility of qBittorrent screens | The Torrents board has a spoken label for each row (state first) and each summary chip, a live region for "no match", and was checked for tap target, label and contrast guidelines at 320 dp and 300% text. | Partial | `test/widget/torrents_board_test.dart`; `qbittorrent_en.arb` | #577, #578 | Widget tests only, no TalkBack on a device. The torrent screen and the service page are still to do. |

## 5. Open issues

- P1: #575.
- P2: #577, #578.
- P3: #587 (read only), #588.

## 6. Owner decisions

Decided 2026-12-11 (`docs/decisions/2026-12-11-qbittorrent-read-only-screens.md`): qBittorrent stays read only. FR-031 is not lifted, and no write is made: pause, resume, remove, add, limits, categories, tags, priorities, trackers, recheck, share limits, preferences. Browsing the list is in scope, read only. The write stories (#572, #573, #574, #579 to #586) and the owner-decision bundle (#589) are closed by this. Still open for the owner: whether qBittorrent gets notifications for a finished or errored torrent (#587), given that the library services already announce theirs.

## 7. Verification: what is not verified

qBittorrent is partly verified: the sign-in with user name and password and the progress of queue entries ran on 4.4.5 in rounds 2 to 4 of the Sonarr work and again in the Radarr, Lidarr and Readarr rounds as the download client of those servers. Not run by the app: qBittorrent 5.x of any version (only its fixtures), the API key, a ban, host-name refusals other than from fixtures, and every write, because none exists. Claims of this document that rest on upstream source and documentation only, to be confirmed by the real round (#575): the Web API version at which `stop` and `start` replaced `pause` and `resume` (5.0 by the source read, not by a run), that a form body is accepted by `torrents/add` for links, that a category change moves files only with automatic torrent management, that an unknown tag is created by `addTags`, and the exact answer of `add` on each version.
