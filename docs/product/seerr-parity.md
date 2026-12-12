# Seerr parity: what Seerr, Overseerr and Jellyseerr do, what the app does, what is left

Status: product owner reading of `main` at 2752ff25 (2026-12-11), with rows later updated by the pull requests that did the work (the Quick Connect row and the summary were recounted after merging main on 2026-12-12). Nothing was run for the reading itself, on a device or against a server, and no Seerr, Overseerr or Jellyseerr was built or started: every row was checked by locating the code, and the test that covers it where there is one. Where a row says Done, the files named were found; the tests run against fixtures of Seerr 3.5.2 (67 files), Jellyseerr 2.7.3 (18 files) and Overseerr 1.35.0 (17 files), the last two reads only apart from one recorded 404 of Quick Connect in `packages/modules/seerr/test/fixtures`, not against a phone and not against a real server during this audit. `docs/verification-matrix.md:44-46` and `docs/user/supported-versions.md:30,39-40` still list all three as Unverified.

## 1. How this was made

- Upstream read: the three projects at their latest release tags, shallow-cloned into a scratch directory as untrusted text and only read, never run: Overseerr v1.35.0 (cited `O`, archived), Jellyseerr v2.7.3 (`J`) and Seerr v3.5.2 (`S`). `Fallenbagel/jellyseerr` now carries the Seerr 3.x tags (v3.5.1, v3.5.2): the two projects merged into `seerr-team/seerr`, so "Jellyseerr 2.x" ends at 2.7.3 and Seerr is its successor and Overseerr's. Read: `server/routes/{index,request,issue,issueComment,auth,discover,search,movie,tv,media,service,collection,person}.ts`, `server/routes/user/index.ts`, `server/entity/{MediaRequest,Media}.ts`, `server/subscriber/MediaRequestSubscriber.ts`, `server/lib/{permissions,downloadtracker}.ts`, `server/middleware/auth.ts`, `server/constants/media.ts`, `server/interfaces/api/*`, and `seerr-api.yml` (S), `overseerr-api.yml` (O), `jellyseerr-api.yml` (J).
- Source read here: `packages/modules/seerr` (module, API, session handler, adapters, screens, ARB, contract and widget tests, fixtures, allow-list), `packages/core` (request provider, notification engine, credentials, session), `apps/arr_client` (Home requests sections, service tiles, service page, search request status, notification wording, discover), `docs/` (wiki Requests and Notifications, connections, supported versions, verification matrix, release checks, state colours, service tiles, devstack) and `specs/001-arr-companion-app` (story 9, FR-040, FR-041, "Out of Scope for 1.0") and the constitution.
- The format and the status words are those of [qbittorrent-parity.md](qbittorrent-parity.md) and [bazarr-parity.md](bazarr-parity.md): Done (the code on `main` delivers the row), Partial (some of it is on `main`; the Note says what is not), Missing (nothing on `main`), Out of scope (a product rule or an owner decision; the Note cites it).
- Rules for scope: constitution principle I ("Usage, Not Configuration": requesting, approving and reporting are usage; Seerr's settings, users, servers, notification agents and jobs are configuration and are held for the owner); no path editing and no moving files; no iCal; importing existing is in scope for the library services and does not apply to a request service. Choosing among options that already exist on the server (a quality profile) is usage by the constitution; a root folder choice is a question for the owner (section 6).
- Every Missing and Partial row names the story that carries it (opened with this document).
- Abbreviation: `seerr/` is `packages/modules/seerr/`; `lib/` under it is `seerr/lib/src`.

## 2. Summary

| Status | Rows |
|---|---|
| Done | 38 |
| Partial | 9 |
| Missing | 9 |
| Out of scope | 14 |
| Total | 70 |

Left, in order of priority:

- Left (P1): #607 the real-server round on Seerr 3.5.2 and Jellyseerr 2.7.3 (Overseerr cannot be set up without a Plex account), with recorded writes for 2.7.3.
- Left (P2): #608 request rows coloured and worded by state, with what is being fetched; #609 filter and sort the request list; #612 title page with season states and requests.
- Left (P3): #613 choose server, profile and root folder among the server's own (held for the owner); #614 a Sonarr series or Radarr movie says whether it was requested; #615 issue filters, counts, season or episode; #616 Discover extras; #617 account page; #619 quiet status probe and version table.
- Already there: the service page and Home tile with request counts and the servers Seerr cannot reach, Discover (trending, popular, upcoming, search, genre, network and studio, recommendations), the title page with the standard and 4K state, requests of a movie, a series by season and in 4K with quota, permission and duplicate checks, an unknown outcome that is never repeated by itself, approve, decline, retry and delete, each asking first, issues (list, report, comment, resolve, reopen), the Requests list, Home's waiting and own requests, notifications for a new request, for an own request being approved, declined or available, and for a failed request, sign-in with a local account, a media server account, Jellyfin Quick Connect or an API key, CSRF and the session cookie, version recognition of the three products, and an allow-list of exactly these reads and writes.

## 3. What Seerr is, for the app

- A request manager for movies and series in front of Radarr and Sonarr (and a Plex, Jellyfin or Emby library): users discover titles from TMDB, request them, a manager approves, and Seerr adds the title to Radarr or Sonarr and follows it until it is available. API under `/api/v1` (`S server/routes/index.ts` 48-181). Three products share it: Overseerr 1.x (Plex only; archived), Jellyseerr 2.x (adds Jellyfin and Emby), Seerr 3.x (the merge, with Quick Connect, blocklist, override rules). Music and books are not requested here: Seerr has movies and series only, so Lidarr and Readarr have no link to it.
- Every route is behind `isAuthenticated()`; the settings routes need the admin right (`index.ts` 156; O 141; J 149). The signed-in identity is a session cookie (`connect.sid`) or, with the header `X-API-Key` equal to the server's key, the first administrator (user id 1), or the user named in `X-API-User` (`S server/middleware/auth.ts` 12-27). So an API key is an administrator in every case.
- CSRF: with the setting on, a write needs the `XSRF-TOKEN` cookie value in `X-XSRF-TOKEN` and the `_csrf` secret cookie; a missing token answers 403 "invalid csrf token" (`S server/index.ts` 195-227; O 125-155; J 161-191). The module reads both cookies from a first read and sends both (`seerr/lib/src/api/csrf.dart`).
- Rights are bits of the `permissions` of `auth/me` (`S server/lib/permissions.ts` 1-30): admin 2, manage settings 4, manage users 8, manage requests 16, request 32, auto-approve 128, auto-approve movie 256 and series 512, request 4K 1024, 4K movie 2048, 4K series 4096, request advanced 8192, request view 16384, auto-approve 4K 32768, 4K movie 65536, 4K series 131072, request movie 262144, series 524288, manage issues 1048576, view issues 2097152, create issues 4194304, auto-request 8388608 and 16777216 and 33554432, recent view, watchlist view, manage and view blocklist. Admin implies all.
- Request status: 1 pending, 2 approved, 3 declined, 4 failed, 5 completed. Media status: 1 unknown, 2 pending, 3 processing, 4 partially available, 5 available, 6 blocklisted (S; `BLACKLISTED` in J; none in O), 7 deleted (S; 6 in O) (`server/constants/media.ts` of each). A request that is approved is "processing" until its media is available (`S request.ts` 348-435).
- The writes the app makes: `POST request` (create; 201, 202 nothing stored, 403 permission, quota or blocklisted, 409 duplicate: `S request.ts` 313-345, `MediaRequest.ts` 38-42, 94-259, 439-445), `POST request/{id}/approve` and `decline` (`MANAGE_REQUESTS`; 409 unless pending: `S request.ts` 794-840), `POST request/{id}/retry` (409 unless failed: 754-790), `DELETE request/{id}` (204; 401 without the right: 719-750), `POST issue`, `POST issue/{id}/comment`, `POST issue/{id}/open|resolved`, and the sign-in and sign-out (`auth/local`, `auth/jellyfin`, `auth/logout`). A write that makes Seerr act on Radarr or Sonarr: a request that is created approved (an account with `MANAGE_REQUESTS`, admin or the matching auto-approve bit) is sent in the same call (`MediaRequest.ts` 335-365, 450-480; `MediaRequestSubscriber.ts` `afterInsert` 1138-1155, `sendToRadarr` 184, `sendToSonarr` 507); approve and retry send it in `afterUpdate` (1101-1115); decline and delete send nothing, and delete removes only the request (`afterRemove` 1180-1190).
- Reads the app uses: `status`, `settings/public`, `auth/me`, `search`, `discover/trending|movies|tv|{movies|tv}/upcoming|{movies|tv}/genre|tv/network|movies/studio`, `genres/{movie|tv}`, `movie/{id}`, `tv/{id}`, `{movie|tv}/{id}/recommendations`, `user/{id}/quota`, `request` (list), `issue`, `issue/{id}`, `imageproxy/**`. Allow-listed but unused: `tv/{id}/season/{n}` and `request/count` (`seerr/test/allow_list.dart:23,45`). Reads it does not use: see the rows.
- Writes the app must not make (configuration, or destructive on another service): `settings/*` (servers, Plex, Jellyfin, notification agents, jobs, cache, logs, users import, discover sliders), `user` (create, edit, delete, permissions), `PUT request/{id}` (edit a pending request's server, profile, root folder, seasons, owner), `media/{id}/{status}` (mark available or processing), `DELETE media/{id}` and `DELETE media/{id}/file` (deletes a file in Radarr or Sonarr), `overrideRule`, `blocklist` or `blacklist` writes, `auth/reset-password`, and the `userId` and `ignoreQuota` fields of a request. The allow-list refuses all of them (`seerr/test/contract/allow_list_test.dart`).
- Traps for truthful writes: a 201 is not "downloading": the request may be pending; a 202 stores nothing ("No seasons available to request"); a 409 on approve means another manager decided first; the 401 of a refused delete (not 403); an expired session answers 401 or the 403 "You do not have permission to access this endpoint" (`seerr/lib/src/api/refusals.dart`, `session_handler.dart:52-54`); `request/count` is server-wide and has no failed member; advanced fields in a body are silently ignored without the right (`MediaRequest.ts` 265-292).
- Secrets and sensitive text: the API key is the administrator's; the user's password is kept in the credential record and sent only to the saved address (core `credential_json.dart`); root folder paths and Radarr or Sonarr names appear in `service/*` and in the request list (`rootFolder`, `profileName`); the module reads none of those today.

## 4. Feature by feature

### Connection and versions

| Seerr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Sign in with a local account (email and password) | `POST auth/local` with a CSRF header; the `connect.sid` cookie is kept as the session; the email goes in the user name field. | Done | `seerr/lib/src/api/session_handler.dart:11-50`; `seerr/test/contract/login_test.dart:45-127`; `S auth.ts` 862-912; `O auth.ts` 189; `J auth.ts` 599 | none | Fixtures of 3.5.2 only; not run against a real server (#607). |
| Sign in with a media server account (Jellyfin, Emby) | `POST auth/jellyfin` with user name and password; refused on a server without it (Overseerr). | Done | `session_handler.dart:14-18`; `login_test.dart:103-127`; `S auth.ts` 255-648; `J auth.ts` 226; `docs/user/connections.md:41-44` | none | The body sends only `username` and `password`; the setup fields (`hostname`, `serverType`) are never sent. |
| API key | Header `X-Api-Key`; checked against `auth/me`; a 403 that is not the no-permission text is not taken for a rejected key. | Done | `seerr/lib/seerr_module.dart:30-34`; `seerr/lib/src/api/refusals.dart:17-23`; `seerr/test/contract/probe_test.dart:41-80`; `S middleware/auth.ts` 12-27 | none | The key signs in as the first administrator (see #617). |
| Plex sign-in | Not offered. | Out of scope | `S auth.ts` 69; `O auth.ts` 28; spec "Out of Scope for 1.0" line 598 | none | Owner decision (spec). An Overseerr with only Plex accounts is used with a local password or the API key (`docs/user/connections.md:41-44`). |
| Jellyfin Quick Connect | A code is shown, approved in a Jellyfin app, and the session cookie is kept; no password is stored. Polls every 3 seconds for 5 minutes, stops on cancel, on leaving and in the background, and words expired, timed out, refused account, no Quick Connect on this server, no Jellyfin, Quick Connect off and network. | Done | `seerr/lib/src/api/session_handler.dart`; `core/lib/src/session/quick_connect_run.dart`; `apps/arr_client/lib/features/onboarding/quick_connect_dialog.dart`; `seerr/test/contract/quick_connect_test.dart`; `docs/decisions/2026-12-12-seerr-jellyfin-quick-connect.md`; `S auth.ts` 649-860; `S seerr-api.yml` 4109, 4132 | none | Seerr 3.x only (Jellyseerr 2.7.3 answers 404 and the app says so). Run against a throwaway Seerr 3.5.2 with Jellyfin 10.11.11, not on a device. |
| Session cookie, CSRF double submit, session end | Both CSRF cookies read from `auth/me` and sent; "invalid csrf token" read as writes refused; 401 or no-permission 403 ends the session and signs in again once. | Done | `seerr/lib/src/api/csrf.dart`; `seerr_api.dart:30-62`; `seerr/test/contract/csrf_test.dart`; `session_test.dart`; `S server/index.ts` 195-227 | none | Stored credential record keeps the password for the sign-in again (core). |
| Failure classes of a sign-in | Wrong password, disabled login, a login page served as success, a firewall page, no answer: each worded. | Done | `session_handler.dart:52-70`; `probe_test.dart:181-280`; `login_test.dart:97-127` | none | |
| Product and minimum by version | Major 0 or 1 is Overseerr (minimum 1.34), 2 Jellyseerr (2.0), newer Seerr (3.0); development builds accepted; newer than tested noticed; too old refused with the minimum named. | Done | `seerr/lib/src/api/probe.dart:11-95`; `probe_test.dart:60-180`; `docs/user/supported-versions.md:30,39-40` | none | Tested 3.5.2, 2.7.3, 1.35.0. |
| Status read without the server's update check | The probe reads bare `status`, which makes the server ask GitHub when its `versionCheck` is on. | Partial | `probe.dart:42-52`; `S server/routes/index.ts` 50-102 | #619 | `?checkUpdateAvailable=false` skips it. Observation from source; to confirm in the round. |
| Version table and recorded writes for Jellyseerr and Overseerr | Fixtures of 1.35.0 (17 files) and 2.7.3 (18 files, one of them the recorded 404 of Quick Connect) are reads only; 3.5.2 has 67 including every write and the Quick Connect answers. | Partial | `seerr/test/fixtures`; `seerr/test/contract/request_test.dart:192-210` | #607 | Provenance of the 1.35.0 and 2.7.3 files is not recorded in the repository. |
| Real-server round, release notes, wiki, device checklist | None; Discover-with-Seerr boxes only. | Partial | `docs/verification-matrix.md:44-46`; `docs/release-checks.md:1179-1189,1605` | #607 | Matrix says Unverified. A Seerr 3.5.2 and a Jellyseerr 2.7.3 can be run with a Jellyfin from `tool/devstack`; Overseerr needs Plex. |

### Discover and search

| Seerr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Trending, popular movies and series, upcoming | Five chips with paging; each tile has a poster, the type, the year and the state. | Done | `seerr/lib/src/adapters/discovery.dart:15-30`; `seerr/lib/src/screens/discover_screen.dart`; `seerr/test/contract/discovery_test.dart`; `S discover.ts` 105, 367, 418, 679, 729 | none | Recorded on 3.5.2; 2.7.3 and 1.35.0 for genres, networks, studios only. |
| Search by name | A search box on Discover and in the app-wide search; request status on each result. | Done | `discovery.dart:67-80`; `apps/arr_client/lib/features/search/search_request_status.dart`; `S search.ts` 11 | none | |
| Browse by genre, network, studio | Chips from `genres/{movie\|tv}`; networks and studios from a title. | Done | `discovery.dart:33-64`; `docs/decisions/2026-12-07-discover-genre-and-network-chips.md`; `S discover.ts` 253, 315, 565, 627 | none | |
| Recommendations of a title | A shelf on the title page. | Done | `discovery.dart:83-90`; `S movie.ts` 63; `S tv.ts` 102 | none | |
| Similar titles, a movie's collection, cast and person pages, ratings | Not read. | Missing | `S movie.ts` 109, 158, 196; `S tv.ts` 147; `S collection.ts` 10; `S person.ts` | #616 | |
| Hide what is available, requested, blocklisted | The server's flags are not read; titles are marked, none hidden. | Missing | `S settingsInterfaces.ts` 24-54 (`hideAvailable`, `hideRequested`, `hideBlocklisted`) | #616 | |
| Language, keyword, watchlist shelves, keyword and company search | Not offered. | Out of scope | `S discover.ts` 193, 505, 805, 942; `S search.ts` 63, 86 | none | Own choice for now (#616 lists them as not built). Watchlist is absent from Overseerr 1.35. |
| Posters through the server's image proxy or TMDB | Poster from `imageproxy/tmdb/t/p/w500` (Jellyseerr 2.6+, Seerr), `imageproxy/t/p/w500` (earlier) or TMDB when image caching is off. | Done | `seerr/lib/src/adapters/server.dart:20-30`; `records.dart:104-112`; `seerr/test/contract/poster_test.dart` | none | Public artwork rule: `docs/decisions/2026-11-26-public-artwork-is-loaded-from-wherever-a.md`. |

### Media detail

| Seerr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Movie detail with the state of the standard and the 4K version | A title page with the availability and the request status of each variant, buttons that follow the rights. | Done | `seerr/lib/src/screens/title_screen.dart:72-219`; `adapters/records.dart:80-102`; `S movie.ts` 16; `S server/constants/media.ts` | none | |
| Series detail with the state of each season | Seasons are read for the request form; the title page shows no season list. | Partial | `seerr/lib/src/adapters/seasons.dart:62-110`; `title_screen.dart`; `S tv.ts` 17; `S Media.ts` 146 | #612 | |
| Season list with episodes | `tv/{id}/season/{n}` is allow-listed and not read. | Missing | `seerr/test/allow_list.dart:23`; `S tv.ts` 69 | #612 | TMDB data only, no availability. |
| Episode status | Seerr has none; availability is by season. | Out of scope | `S tv.ts` 69-100; `S downloadtracker.ts` 14-25 (an episode is named only while it downloads) | none | Not in the API. |
| Who requested a title and what became of each request | One status line per variant (the newest request). | Missing | `records.dart:128-140`; `S Media.ts` 146, 443 | #612 | |
| What is being fetched (progress of the request) | `downloadStatus` and `downloadStatus4k` of a media object are not read. | Missing | `S downloadtracker.ts` 14-25; `S Media.ts` 224-225, 384-396; `O Media.ts` 145-146 | #608 | Percent, time left, status from Radarr's or Sonarr's queue. |

### Requests

| Seerr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Request list | A Requests screen (poster, name, type, year, 4K, seasons, requester, status, availability) with paging; a member sees their own requests, an account with `REQUEST_VIEW` or `MANAGE_REQUESTS` all. | Done | `seerr/lib/src/screens/manage/requests_screen.dart`; `adapters/requests.dart:131-174`; `seerr/test/contract/request_test.dart:192-272`; `S request.ts` 38-170 | none | |
| Status colours, words and icons | Status and availability as two plain lines with icons and words; no state colour (none of `ItemStateColors` in the module). | Partial | `requests_screen.dart:196-206`; `labels.dart:27-70`; `docs/design/state-colours.md` | #608 | Wanted: pending orange, approved or processing purple, available green, declined and failed red. |
| Filters, sort, movies or series, mine or everyone's | None on the screen (Home asks for waiting and own). | Missing | `S request.ts` 38-127 (`filter`, `sort`, `sortDirection`, `mediaType`, `requestedBy`); `seerr/test/allow_list.dart:41-45` | #609 | |
| Waiting requests and own requests on Home | Two sections; a manager sees waiting ones, anyone their own; tap opens the title or the list. | Done | `apps/arr_client/lib/features/home/requests_section.dart`; `requests_data.dart`; `docs/design/service-tiles.md:20-21` | none | |
| Request counts on the service page and the Home tile | The page and the tile read `request/count` once (own counts from filtered list reads for an account that sees only its own requests); waiting orange, approved or processing purple, available green, declined and failed red, with words and icons; a warning while requests wait for an account that manages them; the own quota; Requests, Issues and Discover shortcuts. | Done | `seerr/lib/src/adapters/board.dart`; `apps/arr_client/lib/features/home/dashboard/request_dashboard.dart`; `service_tiles_data.dart`; `seerr/test/contract/board_test.dart`; `apps/arr_client/test/features/home/request_dashboard_test.dart`; `docs/decisions/2026-12-12-seerr-service-page-tile-and-health.md` | none | Recorded on 3.5.2 (`request_count.json`); a count of `processing` and `available` above 0 is not in the recording. |
| Servers Seerr cannot reach (health) | `serviceErrors` of the failed-requests list read is a warning per server, for an account that sees every request; no notification is offered. | Done | `seerr/lib/src/adapters/board.dart`; `seerr/test/contract/board_test.dart`; `S request.ts` 280-300 | none | Recorded on 3.5.2 (`requests_failed.json`); Overseerr 1.35.0 and Jellyseerr 2.7.3 send no `serviceErrors`. |
| Request a movie | A form from a title or a tile: standard or 4K, with the rights and quota checked first. | Done | `seerr/lib/src/screens/request_screen.dart`; `adapters/requests.dart:98-127`; `request_test.dart:60-95` | none | |
| Request a series with chosen seasons, all remaining, specials | Season rows with their state; "all seasons" where the server takes only that (`partialRequestsEnabled` false); specials follow `enableSpecialEpisodes`; no season left blocks the request. | Done | `adapters/seasons.dart`; `screens/seasons_controller.dart`; `seerr/test/contract/seasons_test.dart`; `S MediaRequest.ts` 439-445 | none | |
| Request in 4K | A second button where `movie4kEnabled` or `series4kEnabled` and the account may. | Done | `api/permissions.dart:20-34`; `api/probe.dart:95-110`; `request_test.dart:76` | none | |
| Say what the request will do before sending | The form says whether the account's request is approved at once and passed on to Radarr or Sonarr if one is set up, or waits for a manager, from the auto-approve, manage requests and admin bits. | Done | `seerr/lib/src/api/permissions.dart`; `seerr/lib/src/screens/request_screen.dart`; `core/lib/src/models/request_rules.dart`; `identity_test.dart`; `S MediaRequest.ts` 335-365, 450-480 | none | The rule and the bit values are the same in O 1.35.0, J 2.7.3 and S 3.5.2. Checked on a throwaway Seerr 3.5.2: an administrator's request came back status 2 and the movie appeared in Radarr; a member's came back status 1 and Radarr had nothing. Sonarr, 4K, Overseerr and Jellyseerr were not run; series and 4K are covered by labelled edited-copy tests only. |
| Say what happened (the answer's status) | The message is worded from the status of the 201 answer: waiting, approved and passed on, approved and being fetched, or not said. | Done | `seerr/lib/src/screens/request_screen.dart`; `seerr/lib/src/l10n/seerr_en.arb` (`requestSent*`); `request_test.dart`; `screens_test.dart` | none | Recorded 3.5.2 answers `request_created_admin` and `request_created_user`. |
| Quota | The own quota (movies, series by season, days) shown before and after a request. | Done | `adapters/requests.dart:62-85`; `screens/quota_screen.dart`; `S user/index.ts` 832-862 | none | Another user's quota needs two rights; not read. |
| Duplicate, blocklisted, no permission, quota exceeded, no seasons | Each worded from the server's message; 202 is not taken for a request. | Done | `adapters/requests.dart:106-125`; `request_test.dart:116-145`; `S request.ts` 322-337 | none | |
| Unknown outcome: not sent again by itself | "It is not known whether it arrived. Check its status before sending it again", with a confirm to send again; no automatic read-back. | Partial | `screens/request_sends.dart`; `request_test.dart:145-155`; `seerr_en.arb` (`requestOutcomeUnknown`, `sendAgain`) | #606 | Read back from the title's `mediaInfo.requests`. |
| Choose server, quality profile, root folder, tags | Not offered: the server's defaults apply. | Out of scope | `S MediaRequest.ts` 265-292; `S service.ts` 14-170; constitution principle I | #613 | Held for the owner (section 6): choosing among server-offered options is usage; a root folder is a path. |
| Typed root folder or path, request on behalf of another user, ignore quota, language profile | Not offered, not sent: the allow-list body is closed. | Out of scope | `S requestInterfaces.ts` 12-27; `seerr/test/allow_list.dart:57-65` | none | Owner rule: no path editing; the rest is user management. |
| Edit a pending request | Not offered. | Out of scope | `S request.ts` 470-715 | none | Sends server, profile, root folder, seasons, owner. Own choice: decline and request again. |

### Managing requests

| Seerr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Approve | A button for an account that manages requests, on a waiting request; asks first (title, 4K, seasons, requester, sent to Radarr or Sonarr now); the list is read again before sending; the status of the answer is read. | Partial | `requests_screen.dart`; `adapters/requests.dart:176-183`; `S request.ts` 794-840; `S MediaRequestSubscriber.ts` 1101-1115 | to open | The server and quality profile name the requester chose are not shown: no recording carries `profileName`. |
| Decline | Asks first ("nothing is fetched for it"). | Done | `requests_screen.dart:40-62`; `seerr_en.arb` (`declineConsequence`) | none | |
| Retry a failed request | A button on failed requests; asks first and says it failed before and is sent to Radarr or Sonarr now; the answer's status is read. | Done | `manage_rules.dart:9-11`; `requests_screen.dart`; `S request.ts` 754-790 | none | The recorded 3.5.2 retry answers the failed status. |
| Delete a request | Asks first; "Files and downloads are not deleted"; a member may delete own waiting requests. | Done | `requests_screen.dart:40-62`; `S request.ts` 719-750; `S MediaRequestSubscriber.ts` 1180-1190 | none | Source confirms delete removes only the request. |
| Truth of a change | The list is read again after each change; the answer's status is named; 409 (with the status read back), 404 and 401/403 have own words; "unknown" says it is not known and reads back. | Done | `manage/manage_changes.dart`; `manage/send_change.dart`; `requests_screen.dart`; `request_test.dart` | none | |
| Mark available, delete media, delete the files | Not offered; not allow-listed. | Out of scope | `S media.ts` 98-310 | none | Destroys files in Radarr or Sonarr; own choice. |
| Blocklist a title; watchlist; override rules | Not offered. | Out of scope | `S blocklist.ts`; `S watchlist.ts`; `S overrideRule.ts`; `J blacklist` | none | Own choice (blocklist) and configuration (override rules). |

### Users, permissions, notifications

| Seerr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Own permissions read and honoured | Eight rights from `auth/me`; buttons hidden for what the account may not do; a read that fails says so and offers nothing. | Done | `seerr/lib/src/api/permissions.dart`; `seerr/test/contract/identity_test.dart`; `manage/manage_rules.dart`; `S permissions.ts` 1-30 | none | |
| Account page: who is signed in, what it may do | None; the key's meaning is one line in the connection docs. | Missing | `S auth.ts` 33-67; `S middleware/auth.ts` 12-27; `docs/user/connections.md:44` | #617 | |
| Users: list, create, edit, permissions | Not offered. | Out of scope | `S user/index.ts` 36, 170, 524, 567, 619 | none | Configuration: constitution principle I. |
| A user's own requests (`user/{id}/requests`) | Not used; the request list with `requestedBy` serves. | Out of scope | `S user/index.ts` 454 | none | Own choice. |
| Notification: a request waiting for approval | Offered per service for a manager; one notice per request; opens the Requests screen. | Done | `packages/core/lib/src/background/notification_engine.dart:41-56`; `apps/arr_client/lib/app/background/notice_wording.dart:123-135`; `docs/user/notifications.md:21` | none | Not verified on a device (`docs/wiki/Notifications.md`). |
| Notification: own request approved, declined, available, partly available, completed | Offered; opens the title. | Done | `notice_wording.dart:135-150` | none | |
| Notification: a request failed | A switch per service, off at first; one notice for each try of a failed request, naming the title and Radarr or Sonarr; a manager is told of every failed request, a member of their own; opens the Requests screen. | Done | `core/lib/src/background/notification_engine.dart`; `apps/arr_client/lib/app/background/notice_wording.dart`; `seerr/lib/src/adapters/requests.dart`; `core/test/background/events_test.dart`; `seerr/test/contract/request_test.dart`; `docs/decisions/2026-12-13-seerr-failed-request-notification.md` | none | Recorded on 3.5.2 (`requests_failed.json`); not shown on a device. It opens the Requests screen, not yet at a Failed filter (#609). |
| Seerr's own notification agents, push registration | Not offered. | Out of scope | `S settings/notifications.ts`; `enablePushRegistration` | none | Configuration; the app polls (no push). |
| Seerr settings, servers, jobs, cache, logs | Not read, not written; `settings/*` is refused by the allow-list. | Out of scope | `S routes/index.ts` 156 (admin only) | none | Constitution principle I. |

### Issues

| Seerr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| List issues, one issue with its comments | An Issues screen from Discover for accounts that may see issues; type, status, title, reporter. | Done | `seerr/lib/src/screens/manage/issues_screen.dart`; `issue_screen.dart`; `adapters/requests.dart:228-290`; `S issue.ts` 18-100, 229-280 | none | |
| Report an issue on a title, comment | Video, audio, subtitles, other with a message from the title page; comments added; sends are never repeated after an unknown outcome. | Done | `report_issue_screen.dart`; `adapters/requests.dart:292-338`; `seerr/test/contract/issue_test.dart:143-215`; `S issue.ts` 102-165, 280-326 | none | |
| Resolve and reopen | A button for the reporter (with `CREATE_ISSUES`) or a manager. | Done | `manage_rules.dart:19-21`; `adapters/requests.dart:317-330`; `S issue.ts` 327-386 | none | |
| Open and resolved filters, counts, season and episode on a report | None; all issues, newest first. | Missing | `S issue.ts` 18-100, 167-228; `S issueInterfaces.ts` 9-15 | #615 | |
| Edit or delete a comment, delete an issue | Not offered. | Out of scope | `S issueComment.ts` 54-130; `S issue.ts` 387 | none | Own choice. |

### Links with the library services

| Seerr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Request from the app-wide search | A result from Seerr shows its status and Request. | Done | `apps/arr_client/lib/features/search/search_request_status.dart`; `search_requests.dart` | none | |
| Discover and Request from the Sonarr and Radarr pages | Offered when the profile has a Seerr; the Request button opens the Seerr request form and sends nothing itself. | Done | `docs/decisions/2026-12-05-the-sonarr-page-offers-discover-shows-only.md`; `2026-12-06-discover-for-movies-354-item-14-is.md`; `apps/arr_client/lib/features/discover/discover_data.dart` | none | |
| Is a request visible from a title in Sonarr or Radarr? | No: no library screen reads a request; the link goes only from Seerr to the library. | Missing | `apps/arr_client/lib/features/library/library_request.dart` (a library filter hand-over, not a Seerr read) | #614 | |
| Lidarr and Readarr | No link: Seerr has no music or books. | Out of scope | `DiscoveryMediaType` (movie, series) | none | |

### Look and access

| Seerr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Graphic, colourful state | Posters on tiles and rows; state is an icon and a word, no colour yet. | Partial | `seerr/lib/src/screens/discover_screen.dart`; `labels.dart`; `docs/design/state-colours.md` | #608 | |
| Accessibility of the Seerr screens | Spoken labels and text-scale handling covered by widget tests; no TalkBack on a device. | Partial | `seerr/test/widget/screens_test.dart` (42 tests); `manage_test.dart` (40 tests) | #607 | Device checklist boxes for Seerr do not exist yet. |
| Wording in the ARB, no code comments | All Seerr wording in `seerr_en.arb`; no comments. | Done | `seerr/lib/src/l10n/seerr_en.arb` | none | |

## 5. Open issues

- P1: #607.
- P2: #608, #609, #612.
- P3: #613 (held for the owner), #614, #615, #616, #617, #619.

## 6. Owner decisions

1. Root folder (and server and profile) selection among the server's own choices (#613): constitution principle I calls choosing among existing options usage, and the owner rule says no path editing and no moving files. Recommendation: allow the server and the quality profile by name only for an account with the "request advanced" or "manage requests" right; decide separately whether a root folder may be chosen by its name and free space. Until decided, the server's defaults apply and nothing is sent.
2. Settled (2026-12-13): a notification for a failed request is offered, for managers and for a member's own (#611).
3. Notification for a request waiting for approval: already offered (a switch per service, off at first; `docs/user/notifications.md:21`); no decision is needed unless the owner wants it on by default or grouped.
4. Jellyfin Quick Connect sign-in (#618): wanted (owner decision 2026-12-11), built.
5. Plex sign-in stays out (spec); confirm that an Overseerr with only Plex users is served by a local password or the API key.
6. Settled (2026-12-11): Approve and Retry ask first (#606).
7. Whether the API key may be used for approvals at all (it is the first administrator): the audit proposes a notice, not a refusal (#617).
8. Cross-service link on Sonarr and Radarr pages (#614): read only, one read of Seerr per page; confirm it may cost that read.
9. Changes to Seerr's own settings (servers, users, notifications, jobs) stay held for the owner and are not proposed.

## 7. Verification: what is not verified

Seerr is Unverified: no real Seerr, Overseerr or Jellyseerr was run for the module, and `docs/verification-matrix.md` says so. What exists is contract tests against recorded sanitised fixtures (3.5.2 complete; 2.7.3 and 1.35.0 reads), a local fake server for the CSRF and session tests, and widget tests.

A real round is feasible for Seerr 3.5.2 and Jellyseerr 2.7.3 with `tool/devstack`: the stack already has `seerr` (3.5.2), `jellyfin` (10.11.11), Sonarr and Radarr, and `jellyseerr` 2.7.3 and `overseerr` 1.35.0 in the profile `best-effort`. Seerr and Jellyseerr can be set up with a Jellyfin account, with Radarr and Sonarr linked and a second Radarr as the 4K server; that proves sign-in with a media server account, a local account and the API key, a pending request by a member, an approved request by an administrator (the movie appears in Radarr), approve, decline, retry (point one Radarr at a dead address), delete, issues, quota and the polling notifications. It cannot prove a real download (no indexer), `downloadStatus` progress, or Plex sign-in, and Overseerr 1.35.0 cannot finish its setup wizard without a Plex account, so Overseerr stays best effort. Claims of this document that rest on upstream source only, to be confirmed by the round (#607): the filters and `mediaType` and `sortDirection` on Overseerr and Jellyseerr; `status?checkUpdateAvailable=false` on the older versions; the absence of a `failed` member in `request/count`; and `pageInfo.results` in the list answer.
