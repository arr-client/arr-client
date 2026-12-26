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
