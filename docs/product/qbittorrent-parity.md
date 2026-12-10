# qBittorrent parity: what qBittorrent does, what the app does, what is left

Status: product owner reading of `main` at bfd5df28 (2026-12-10). Nothing was run for the reading itself, on a device or against a server, and qBittorrent was not built or started: every row was checked by locating the code, and the test that covers it where there is one. Where a row says Done, the files named were found; the tests run against fixtures of qBittorrent 4.4.5, 5.1.4 and 5.3.1 (`packages/modules/qbittorrent/test/fixtures`), not against a phone and not against a real server during this audit.

## 1. How this was made

- Upstream read: the WebUI API documentation of [qBittorrent](https://github.com/qbittorrent/qBittorrent/wiki) for 5.0 (`WebUI-API-(qBittorrent-5.0).md`, cited below as W5, with line numbers) and for 4.1 (W4), the `WebAPI_Changelog.md` of master, and the source at the tags release-5.1.4 and release-4.4.5: `src/webui/webapplication.cpp`, `src/webui/api/{torrentscontroller,synccontroller,transfercontroller,appcontroller}.cpp`. The files were fetched as untrusted text into a scratch directory and only read. 4.4.5 is the module's minimum (`minimumVersion: '4.4'`), 5.3.1 its tested version; 5.1.4 stands for the 5.x command names.
- Source read here: `packages/modules/qbittorrent` (module, API, session handler, adapters, contract tests, fixtures, allow-list), `packages/core` (request bodies, session), `apps/arr_client` (queue progress slot and lines, module list), `docs/` (wiki Queue-and-downloads, service tiles, state colours, supported versions, verification matrix, release checks, reverse proxies) and `specs/001-arr-companion-app` (FR-030, FR-031, "Out of Scope for 1.0") and the constitution.
- The format and the status words are those of [bazarr-parity.md](bazarr-parity.md): Done (the code on `main` delivers the row), Partial (some of it is on `main`; the Note says what is not), Missing (nothing on `main`), Out of scope (a product rule or an owner decision; the Note cites it).
- Rule for scope: until now qBittorrent was read only, for the progress of queue items. FR-031 ("The app MUST NOT change anything in a download client") and the spec's "Out of Scope for 1.0" (managing downloads in a download client, opening magnet and torrent files) still say so. The owner has asked for qBittorrent as a full service, so the first story (#572) is a decision record that lifts both for the writes listed here. What stays out follows the owner's product rules: no path editing and no moving of files (no `setLocation`, no rename of files or folders, no save path chosen when adding, unless the owner decides), no iCal, and no change to qBittorrent's own configuration (its preferences are held for the owner). My own choices, not the constitution's or the rules above, are marked "own choice" in the Note.
- Every Missing and Partial row names the story that carries it (opened with this document).

## 2. Summary

| Status | Rows |
|---|---|
| Done | 10 |
| Partial | 7 |
| Missing | 28 |
| Out of scope | 13 |
| Total | 58 |

Left, in order of priority:

- Left (P1): #572 the write foundation (decision to lift FR-031, 4.4 against 5.x command names, read-back truth, allow-list of exact writes), #573 pause and resume, #574 remove with the files kept or deleted said in words, #575 the real-server round with release notes, wiki and device checklist.
- Left (P2): #576 torrent list, #577 torrent screen (details, files, trackers), #578 service page and Home tile with speeds and counts, #579 add by magnet or URL, #580 add by file, #581 category and tags, #582 speed limits, #583 per-file priority.
- Left (P3): #584 trackers, #585 recheck, force start, queue position and the toggles, #586 share limits, #587 notifications (owner decision), #588 system pages, #589 owner decisions (save path on add, category folders, preferences, share-menu add, peers, rename, RSS, search).
- Already there: connection with user name and password or an API key, the version check (4.4 up to newer than tested), the failure classes (wrong password, ban, host name refused, proxy page), the session cookie under any name, the progress, speed, time left and state of a torrent in a Sonarr or Radarr queue row, hashes of version 1 and 2, and an allow-list of exactly the reads and the login.

## 3. What qBittorrent is, for the app

- A BitTorrent client with a web interface and a JSON API under `/api/v2/APIName/methodName` (W5 line 129). The service the Sonarr, Radarr, Lidarr and Readarr download clients point to; their queue rows already say what qBittorrent reports.
- Authentication: a user name and password through `POST auth/login` giving a session cookie (named `SID` by default on 4.4 and 5.0, `QBT_SID_<port>` on some versions, W5 lines 139-175; `webapplication.cpp` 4.4 line 66, 5.x line 73), or from 5.2 an API key as `Authorization: Bearer` (changelog 2.17.0, #25210). Login answers 200 `Ok.` or `Fails.` before 5.2.0 and 204 or 401 from it; 403 means the address is banned (W5 lines 148-153). A write with an expired session is refused with 403 (`webapplication.cpp` 5.x line 327).
- CSRF and host header: with the checks on (the default), a request with an `Origin` or `Referer` of another host answers 401, and so does a `Host` that is not in the allowed list; a request with neither header is permitted (`webapplication.cpp` 5.x lines 619-622, 786-835; 4.4 lines 524-527, 660-720). The app sends neither header; a proxy that adds one for a different host is the usual cause of a 401.
- Methods: GET or POST by default; 405 to a wrong one from 4.4.4 (W5 line 129; `webapplication.cpp` 5.x lines 340-352). All writes the app uses are POST.
- The reads the app uses: `app/version`, `torrents/info`. Allow-listed but unused: `app/webapiVersion`. Reads it does not use: `sync/maindata` (with `rid`), `transfer/info`, `transfer/speedLimitsMode`, `transfer/downloadLimit` and `uploadLimit`, `torrents/properties`, `files`, `trackers`, `categories`, `tags`, `app/buildInfo`, `log/main`.
- The writes the module needs: `torrents/stop` and `start` (5.x) or `pause` and `resume` (4.4), `torrents/delete` with `deleteFiles`, `torrents/add` (multipart; links or files), `torrents/setCategory`, `addTags` and `removeTags`, `transfer/setDownloadLimit` and `setUploadLimit`, `transfer/toggleSpeedLimitsMode`, `torrents/setDownloadLimit` and `setUploadLimit`, `torrents/filePrio`, `torrents/addTrackers`, `removeTrackers`, `editTracker`, `reannounce`, `recheck`, `setForceStart`, the queue priorities, `toggleSequentialDownload`, `toggleFirstLastPiecePrio`, `setShareLimits`.
- Writes the app must not make (product rules or own choice): `torrents/setLocation`, `renameFile`, `renameFolder`, `rename`, `setSavePath`, `setDownloadPath`, `setAutoManagement`, `app/setPreferences`, `app/shutdown`, `torrents/createCategory`, `editCategory` and `removeCategories` (they carry a save path; owner decision), `torrents/addPeers`, `transfer/banPeers`, `rss/*`, `search/*`, `torrentcreator/*`, `app/setCookies`, `torrents/downloadFile`.
- Differences between 4.4 and 5.x that the module must carry (each is in #572): `pause` and `resume` became `stop` and `start` (4.4 `torrentscontroller.cpp` lines 858, 866; 5.x lines 1046, 1054; the 5.x file has no `pause`), `paused` became `stopped` when adding (4.4 line 648; 5.x line 820), the states `pausedDL` and `pausedUP` became `stoppedDL` and `stoppedUP`, the list filters `paused` and `resumed` became `stopped` and `running` (4.4 line 249; 5.x line 328), `setSpeedLimitsMode` exists from 5.x only (4.4 has the toggle alone), `shareLimitAction` and `inactiveSeedingTimeLimit` are 5.x, the add answer changed from `Ok.` or `Fails.` in a 200 to 200, 202, 409 and 415 from 5.2 (W5 lines 1920-1927), the login answer changed (above), `torrents/info` has `isPrivate` from 5.0 (W5 line 1250 region) and `error` text from WebAPI 2.17.0.
- Traps for truthful writes: a write to a hash the server does not know answers 200 and does nothing (5.x `torrentscontroller.cpp` lines 142-160); adding answers 200 `Fails.` for a duplicate or a bad link on 4.4 and 5.0 to 5.1 (5.x lines 903-905); `toggle*` calls repeat as a cancel; `deleteFiles` must be sent explicitly; `all` is accepted for hashes and is never sent by the app.
- Secrets and sensitive text: tracker URLs and magnet links carry the user's passkey; `save_path`, `content_path` and file names are paths; the log names client addresses; peers are other people's addresses. Every screen that shows a tracker, a link, a path or a log line redacts through the shared redactor of the Bazarr system pages (#551).

## 4. Feature by feature

### Connection and versions

| qBittorrent feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Sign in with user name and password | `POST api/v2/auth/login` as a form; the answer `Ok.` or 204 gives the cookie; stored as the session; one sign-in, then again once when the session ends (a 403). | Done | `packages/modules/qbittorrent/lib/src/api/session_handler.dart:11-33`; `test/contract/login_test.dart:37-97`; `test/contract/session_test.dart:250-300`; W5 lines 139-175 | none | Run on 4.4.5 (docs/release-checks.md rounds 2 to 4); not on 5.x by the app. |
| Session cookie of any name | The cookie name and value come from the server's `Set-Cookie` (`SID`, a port-qualified name, a renamed one), also beside a proxy's cookie. | Done | `session_handler.dart:47-63`; `login_test.dart:64-97`; W5 line 169; `webapplication.cpp` 4.4 line 66, 5.x line 73 | none | |
| API key | Bearer token from 5.2; a wrong key is `AuthFailed`; refused together with basic authentication on the form. | Done | `lib/qbittorrent_module.dart:22-26`; `test/contract/session_test.dart:303-365`; changelog 2.17.0 (#25210) | none | Fixtures only; no real 5.2 or later server with a key was run (#575). |
| Failure classes of a sign-in | Wrong password (`Fails.` and 401 from 5.2), banned address (403), proxy page, wrong service, missing cookie, no answer, each worded; the 401 names the host-name cause. | Done | `session_handler.dart:35-62`; `login_test.dart:99-181`; `lib/src/l10n/qbittorrent_en.arb`; fixtures `login_wrong.txt`, `login_banned.txt`, `host_rejected.txt` | none | |
| Host name and CSRF refusals | A 401 on a read says it may be the host name or port; basic authentication in front is explained for 5.2 and later. | Done | `qbittorrent_api.dart:30-40`; `probe_test.dart:198-226`; `docs/user/reverse-proxies.md:24-30` | none | Reads only; a write refused by a proxy's Origin header is part of #572. |
| Minimum 4.4, newer than tested | `app/version` parsed; older refused, newer allowed with a notice, release candidates accepted, an empty answer is not a version. | Done | `lib/src/adapters/probe.dart:11-50`; `probe_test.dart:60-135`; fixtures 4.4.5, 5.1.4, 5.3.1 | none | Tested 5.3.1. Run on 4.4.5. Versions 4.5 to 5.0 and 5.1 to 5.2 by a real server: not run (#575). |
| Web API version | `app/webapiVersion` is in the allow-list and fixtures but is never read. | Partial | `test/allow_list.dart:11`; `fixtures/*/app_webapi_version.txt` | #572 | Needed to choose `pause` or `stop`. |
| Contract fixtures of a real server | Fixtures of 4.4.5, 5.1.4 and 5.3.1 for the version, the Web API version, torrents (also queued), login ok, wrong, banned, host rejected and forbidden. | Done | `packages/modules/qbittorrent/test/fixtures`; `test/contract/progress_test.dart:75-129` | none | No fixture of any write, of `maindata`, `transfer/info`, files, trackers, categories or a 5.2 add answer. |
| Real-server round, release notes, wiki, device checklist | Sign-in and queue progress on 4.4.5 by the app (rounds 2 to 4); nothing for qBittorrent's own screens. | Partial | `docs/verification-matrix.md:47`; `docs/user/supported-versions.md:29,162-163`; `docs/release-checks.md` (qBittorrent 4.4.5 rows) | #575 | Matrix says Partly verified. |

### Progress in the queue of the library services

| qBittorrent feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Progress, speed, time left and state of a matching torrent | The queue row and detail of Sonarr, Radarr, Lidarr and Readarr show "qBittorrent: 56% - Downloading, 138 KiB/s, under 1 min"; one read of every torrent. | Done | `lib/src/adapters/progress.dart:21-69`; `apps/arr_client/lib/app/slots/download_progress_slot.dart`; `features/activity/queue/client_progress_lines.dart`; `test/contract/progress_test.dart:164-210`; `docs/wiki/Queue-and-downloads.md:10-12` | none | Run on 4.4.5. |
| Torrent states mapped | Downloading and metadata, stalled, queued, paused or stopped, completed (queued, paused or stopped after finishing), seeding (uploading, forced, stalled), checking, allocating or moving, error and missing files; names of 4.4 and 5.x both. | Done | `progress.dart:72-86`; `progress_test.dart:102-129,211-251`; W5 lines 1296-1316 | none | `pausedUP` and `stoppedUP` read as Completed, though the torrent is stopped; the list story says "Completed, stopped" (#576). The state `unknown` and a missing state read as unknown. |
| Hashes of version 1 and 2 | The version 2 and the version 1 hash of a hybrid are both kept to match a queue entry. | Done | `progress.dart:42-55`; `progress_test.dart:131-162` | none | |
| Cheap read for the queue | One `torrents/info` of all torrents on every poll; six fields kept of about fifty. | Partial | `qbittorrent_api.dart:14`; `progress.dart:21` | #576 | With thousands of torrents this is a large answer each time; `sync/maindata` with `rid`, or `hashes`, is the cheap read (W5 lines 957-1006, 1224). |
| Error reason of a torrent | `error` and `missingFiles` read as Error; the reason text (WebAPI 2.17.0) is not read. | Partial | `progress.dart:86`; changelog 2.17.0 (#25093) | #576 | Newer than the tested version. |

### Reading qBittorrent

| qBittorrent feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| List of torrents with name, size, ratio, speeds, category, tags | No screen of qBittorrent; `routes()` is empty. | Missing | `qbittorrent_module.dart:78`; W5 lines 1212-1292 | #576 | |
| Filter, sort, name search | Not offered. | Missing | `torrents/info` parameters W5 lines 1218-1230 | #576 | The server's filter names differ by version (4.4 `paused`, 5.x `stopped`): filter on the phone from `state`. |
| Incremental sync with `rid` | Not used. | Missing | `sync/maindata` W5 lines 957-1006; `synccontroller.cpp` 5.x lines 355-382, 492-500 | #576 | A wrong `rid` gives `full_update`; fall back to a full read. |
| Torrent details (properties) | Not offered. | Missing | `torrents/properties` W5 lines 1350-1452 | #577 | |
| Files of a torrent, progress and priority | Not offered. | Missing | `torrents/files` W5 lines 1550-1611 | #577 | |
| Trackers of a torrent, status | Not offered. | Missing | `torrents/trackers` W5 lines 1454-1510 | #577 | The URL can carry a passkey: redacted. |
| Categories and tags, read | Not read. | Missing | `torrents/categories` W5 line 2352, `torrents/tags` line 2497 | #581 | |
| Global speeds, limits, connection status | Not read. | Missing | `transfer/info` W5 lines 1038-1096; `transfercontroller.cpp` 5.x lines 66-88 | #578 | |
| Free disk space | Not read; no `DiskSpace` provider. | Missing | `sync/maindata` `server_state.free_space_on_disk`, `synccontroller.cpp` lines 87, 460 | #578 | Free space of the default save path only. |
| Service page and Home tile | The tile shows the connection status only; no counts, no speeds, no health. | Partial | `qbittorrent_module.dart:63-67`; `docs/design/service-tiles.md:47-48` | #578 | |
| Health (disconnected, firewalled, errored torrents) | No `HealthProvider`. | Missing | `transfer/info` `connection_status` W5 lines 1066-1076 | #578 | |
| Version, build and log, redacted | Version only (probe). | Missing | `app/buildInfo` W5 line 227; `log/main` W5 line 786 | #588 | Logs carry client addresses and paths. |

### Writing to qBittorrent

| qBittorrent feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Write foundation: decision, version names, read-back, allow-list | None: the allow-list is three reads and the login, and refuses every write; spec FR-031 forbids a write. | Missing | `test/allow_list.dart:8-17`; `test/contract/allow_list_test.dart:33-100`; spec FR-031; `qbittorrent_api.dart:8-31` | #572 | |
| Pause and resume | Not offered. | Missing | `torrents/stop`, `start` (5.x) and `pause`, `resume` (4.4); W5 lines 1681-1727 | #573 | Truthful: unknown hashes answer 200. |
| Remove a torrent, with or without its files | Not offered. | Missing | `torrents/delete`, `deleteFiles` W5 lines 1729-1758; `torrentscontroller.cpp` 5.x lines 1217-1229 | #574 | Deleting files must be said and cannot be undone; the app cannot see the disk. |
| Add by magnet link or URL | Not offered. | Missing | `torrents/add` `urls` W5 lines 1808-1928 | #579 | `Ok.` and `Fails.` in a 200 before 5.2. |
| Add from a .torrent file | Not offered; the core has no multipart body. | Missing | `packages/core/lib/src/network/request_body.dart:5-17`; W5 lines 1850-1880 | #580 | Shared with Bazarr upload (#553). |
| Add with category, tags, start stopped | Not offered. | Missing | `torrents/add` `category`, `tags`, `paused` or `stopped` W5 lines 1890-1920 | #579 | |
| Set a torrent's category; add and remove tags | Not offered. | Missing | `torrents/setCategory`, `addTags`, `removeTags` W5 lines 2326-2350, 2446-2495 | #581 | A category change may move files when automatic torrent management is on (to confirm in the round). |
| Create, edit and remove a category | Not offered. | Missing | `torrents/createCategory` W5 lines 2381-2445 | #589 | Carries a save path; owner decision. |
| Global download and upload limits | Not offered. | Missing | `transfer/setDownloadLimit` W5 lines 1128-1190 | #582 | |
| Alternative speed limits on or off | Not offered. | Missing | `transfer/toggleSpeedLimitsMode` W5 lines 1098-1126 | #582 | 4.4 can only toggle: read, toggle once, read. |
| Per-torrent speed limits | Not offered. | Missing | `torrents/setDownloadLimit` W5 lines 2168-2190 | #582 | |
| Per-file priority, skip files | Not offered. | Missing | `torrents/filePrio` W5 lines 2112-2137 | #583 | A skipped file may leave a library import waiting. |
| Add, edit and remove trackers; reannounce | Not offered. | Missing | `torrents/addTrackers` W5 lines 1929-1992; `reannounce` line 1784 | #584 | |
| Recheck, force start, queue position, sequential, first and last piece | Not offered. | Missing | W5 lines 1760, 2012-2110, 2588-2658 | #585 | The toggles repeat as a cancel: read, send once, read. |
| Share limits of a torrent | Not offered. | Missing | `torrents/setShareLimits` W5 lines 2192-2222 | #586 | `RemoveWithContent` is the server's own action; the app would not offer it. |
| Notifications for a finished or errored torrent | None from qBittorrent. | Missing | `docs/user/notifications.md` | #587 | Owner decision; the library services already announce their own grabs. |
| Open a magnet link or .torrent file from other apps | Not offered. | Missing | spec "Out of Scope for 1.0" | #589 | Owner decision. |

### Out of scope

| qBittorrent feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Change a torrent's location, save path, download path | Not offered. | Out of scope | `torrents/setLocation` W5 line 2277; owner rule: no path editing, no moving files; decision 2026-12-05 | none | Refused by name in the allow-list test (`allow_list_test.dart:33-100`). |
| Rename a file or a folder | Not offered. | Out of scope | `torrents/renameFile`, `renameFolder` W5 lines 2684-2722; owner rule | none | |
| Save path chosen when adding | Not offered; the server's default or category folder applies. | Out of scope | `torrents/add` `savepath` W5 line 1893; owner rule | #589 | Held for the owner. |
| Automatic torrent management on or off | Not offered. | Out of scope | `torrents/setAutoManagement` W5 line 2564 | none | It makes qBittorrent move files: product rule. |
| qBittorrent's preferences | Not offered, not read. | Out of scope | `app/preferences`, `app/setPreferences` W5 lines 265-700; constitution principle I; FR-019; owner holds | #589 | Holds the web UI user name, host-header and CSRF switches, proxies and folders. |
| Shut down qBittorrent | Not offered; refused by name in the allow-list test. | Out of scope | `app/shutdown` W5 line 251 | none | |
| Log out | The app keeps the session cookie itself; `auth/logout` is refused by the allow-list. | Out of scope | `allow_list_test.dart:33-45`; W5 line 177 | none | Own choice. |
| Rename a torrent | Not offered. | Out of scope | `torrents/rename` W5 line 2303 | #589 | Own choice: the library services match by name and hash. |
| Peers: list, add, ban | Not offered. | Out of scope | `sync/torrentPeers` W5 line 1008, `torrents/addPeers` line 1994, `transfer/banPeers` line 1192 | #589 | Other people's addresses; own choice. |
| RSS feeds and auto-download rules | Not offered. | Out of scope | W5 lines 2724-3036 | #589 | Configuration; own choice. |
| Search plugins and searching torrent sites | Not offered. | Out of scope | W5 lines 3037-3335 | #589 | Prowlarr does the searching here; own choice. |
| Torrent creator, cookies, download one file, super seeding, add as complete (`seedMode`) | Not offered. | Out of scope | `torrentcreator/*`, `app/cookies`, `torrents/downloadFile`, `toggle super seeding` W5 line 2660, `seedMode` W5 line 1899 | none | Own choice: files made, shared secrets or unchecked data. |
| Import existing | A download client has nothing to import: adding a torrent whose data is on the disk is a normal add and qBittorrent's own check. | Out of scope | owner rule: importing existing is in scope for the library services | none | Not applicable to qBittorrent. |

### Look and access

| qBittorrent feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Graphic, colourful state | The queue row names the state in words; no qBittorrent screen has the purple, green, red and orange state board. | Partial | `features/activity/queue/client_progress_lines.dart`; `docs/design/state-colours.md` | #576 | Owner direction: downloading purple, completed green, error red, paused or stalled orange, always with words and an icon. |
| Accessibility of qBittorrent screens | No screens yet; the form for adding a server carries the warnings as text. | Partial | `qbittorrent_en.arb`; `docs/user/reverse-proxies.md` | none | Every story above carries TalkBack, 320 dp, 200% and 300% text. |

## 5. Open issues

- P1: #572, #573, #574, #575.
- P2: #576, #577, #578, #579, #580, #581, #582, #583.
- P3: #584, #585, #586, #587 (owner decision), #588, #589 (owner decision).

## 6. Owner decisions to record

1. Lifting FR-031 and the spec's "Out of Scope for 1.0" for qBittorrent (#572). The audit assumes yes, because the owner asked for a full service, and the decision record must say so before any write is built.
2. Which of these are in: a save path chosen when adding; creating, editing or removing a category (they carry a folder); a read-only view of preferences; adding from the Android share menu or a magnet link (#589). Recommended out, except creating and removing a category without a save path.
3. Whether qBittorrent gets notifications for a finished or errored torrent, given that the library services already announce theirs (#587).
4. Whether the own-choice exclusions stand: log out, rename a torrent, peers, RSS, search plugins, super seeding, seed mode, share limits that remove a torrent with its files (the app would show but never set them), reading the log of peers.
5. How hard to guard `delete` with files: the audit asks for two separate choices in the dialog and never a default (#574); the owner may want a second confirmation for a selection of more than one.
6. Whether a category change that qBittorrent turns into a file move (automatic torrent management) is refused or only warned about (#581); the audit asks to warn and ask.

## 7. Verification: what is not verified

qBittorrent is partly verified: the sign-in with user name and password and the progress of queue entries ran on 4.4.5 in rounds 2 to 4 of the Sonarr work and again in the Radarr, Lidarr and Readarr rounds as the download client of those servers. Not run by the app: qBittorrent 5.x of any version (only its fixtures), the API key, a ban, host-name refusals other than from fixtures, and every write, because none exists. Claims of this document that rest on upstream source and documentation only, to be confirmed by the real round (#575): the Web API version at which `stop` and `start` replaced `pause` and `resume` (5.0 by the source read, not by a run), that a form body is accepted by `torrents/add` for links, that a category change moves files only with automatic torrent management, that an unknown tag is created by `addTags`, and the exact answer of `add` on each version.
