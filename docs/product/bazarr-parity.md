# Bazarr parity: what Bazarr does, what the app does, what is left

Status: product owner reading of `main` at 797bb5df (2026-12-09). Nothing was run for the reading itself, on a device or against a server, and Bazarr was not built or started: every row was checked by locating the code, and the test that covers it where there is one. Where a row says Done, the files named were found; the tests run against fakes and against fixtures of Bazarr 1.5.0 and 1.6.2 (`packages/modules/bazarr/test/fixtures`), not against a phone and not against a real server during this audit.

## 1. How this was made

- Upstream read: the source of [morpheus65535/bazarr](https://github.com/morpheus65535/bazarr) at tag v1.6.2 (the latest release, the version the module names as tested): `bazarr/api` (`episodes/*`, `movies/*`, `series/series.py`, `providers/*`, `subtitles/subtitles.py`, `history/stats.py`, `system/{status,health,tasks,jobs,logs,languages_profiles}.py`). The files were fetched as untrusted text into a scratch directory and only read.
- Source read here: `packages/modules/bazarr` (module, API, adapter, models, screens, contract and widget tests, fixtures, allow-list), `apps/arr_client` (the Subtitles block of the Sonarr and Radarr screens, More entry, service page), `docs/` (wiki Subtitles, verification matrix, supported versions, release checks, service tiles) and `specs/001-arr-companion-app` (user story 10, FR-050, FR-051, FR-019) and the constitution.
- The format and the status words are those of [prowlarr-parity.md](prowlarr-parity.md): Done (the code on `main` delivers the row), Partial (some of it is on `main`; the Note says what is not), Missing (nothing on `main`), Out of scope (an owner decision or FR-019 and constitution principle I; the Note cites it).
- Rule for scope: the app is for using the services. Constitution principle I and FR-019 forbid creating or editing server configuration. Spec story 10 and FR-050 ask for wanted lists, history, automatic and manual subtitle search, download, and deleting and synchronizing a subtitle; FR-051 asks for linking a subtitle instance to the movie and series instances it serves. What follows from those: Bazarr's settings, language profiles as something to edit, providers' accounts, and everything under Settings are out of scope; reading more of what Bazarr knows (providers status, profiles, blacklist, system pages) is in scope when nothing secret is shown. My own choices, not the constitution's, are marked "own choice" in the Note: resetting throttled providers, changing a title's language profile, and the in-place file edits other than synchronize. No path editing and no file moving (decision 2026-12-05); no iCal address; the owner is the only user.
- Every Missing and Partial row names the story that carries it (opened with this document).

## 2. Summary

| Status | Rows |
|---|---|
| Done | 32 |
| Partial | 4 |
| Missing | 4 |
| Out of scope | 10 |
| Total | 50 |

Left, in order of priority:

- Left (P1): #554 a round on a real Bazarr, release notes, wiki and device checklist.
- Left (P2): #546 history statistics strip (optional).
- Left (P3): #552 and #553 are held for owner decisions (blacklist changes; upload, translate, extract).
- Already there: connection and version checks, linked services (Sonarr and Radarr), the Subtitles block on a movie, series and episode, Wanted, History, Blacklist (read only) and Browse for movies and episodes, automatic search for a language, manual provider search with candidates and download, synchronize and delete after a confirmation, every write one-shot with an unknown outcome never repeated, an allow-list of exactly the writes used, and no secret read.

## 3. What Bazarr is, for the app

- Bazarr takes the movies of Radarr and the series of Sonarr, and downloads subtitles for the languages of each title's language profile from many providers (OpenSubtitles, Podnapisi and so on). A title with no profile is not searched. Providers throttle by themselves or by a daily limit.
- The reads the app uses: `GET system/status`, `system/health`, `system/tasks`, `system/jobs`, `system/releases`, `system/logs`, `series`, `movies`, `episodes`, `{episodes,movies}/wanted`, `{episodes,movies}/history` (all paged by `start` and `length` with a `total`), `episodes/blacklist` (paged, no `total`) and `movies/blacklist` (not paged: Bazarr 1.6.2 answers 500 when it is asked for a page), and `providers/{episodes,movies}` (the manual search: it asks every provider and can take minutes).
- The writes the app uses: `PATCH {episodes,movies}/subtitles` (search a language and download the best match), `POST providers/{episodes,movies}` (download one chosen candidate), `DELETE {episodes,movies}/subtitles` (delete a file from the disk), `PATCH subtitles?action=sync` (rewrite the timing of a file in place). Bazarr runs the search and the sync inside the request and answers 204 when done.
- Reads the app does not use yet: `history/stats`. `GET series` also sends the media `path`, which the app does not read.
- Writes the app must not make (constitution I, FR-019, or own choice): `system/settings`, `POST system/tasks` (runs a task such as searching every wanted title), `POST system/jobs`, backups, restart and shutdown, `POST providers` `action=reset`, `PATCH series` and `PATCH movies` (language profile of a title), the in-place `PATCH subtitles` actions other than `sync`.
- Secrets: Bazarr's settings hold provider passwords and tokens and the Sonarr and Radarr API keys; the app never requests `system/settings`. Logs and health texts could carry them or paths, so every screen that shows them redacts: the system pages (#551) pass each text through the shared secret redactor and mask addresses, hosts and paths.

## 4. Feature by feature

### Connection and versions

| Bazarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Connect with the API key, name and version | Probe `api/system/status`, port 6767, key in `X-API-KEY`; `data.bazarr_version` must be present and well formed. | Done | `packages/modules/bazarr/lib/src/adapters/probe.dart`; `test/contract/probe_test.dart` | none | |
| Failure classes | Wrong service, rejected key, proxy page, no answer, malformed answer. | Done | `probe.dart` `_readStatus`; `probe_test.dart` | none | |
| Minimum 1.5, newer than tested | Older refused, newer allowed with a notice. | Done | `probe.dart` `minimumVersion`, `testedVersion` | #554 | Tested 1.6.2. Versions 1.0 to 1.4 were never seen; the minimum is a spec figure (spec line 582), not one that ran. |
| Link to the movie and series services it serves | Linked services chooser; offers only supported Sonarr and Radarr; the Subtitles block appears only where linked. | Done | `apps/arr_client/lib/features/settings/instances/links.dart`; `apps/arr_client/lib/app/slots/subtitles_slot.dart`; FR-051; #184 | none | |
| Contract fixtures of a real server | Fixtures of 1.5.0 and 1.6.2 for the reads and the failed delete. | Partial | `packages/modules/bazarr/test/fixtures` | #554 | No fixture for the real wording of a refused search, a refused download, a throttled provider or a failed sync. |
| Real-server round, release notes, wiki, device checklist | Real 1.5.3 and 1.6.2 only through Sonarr's and Radarr's Subtitles block (rounds 2 to 7; made-up subtitle files; no provider reachable, nothing found or downloaded). | Partial | `docs/release-checks.md` (Bazarr, in detail); `docs/verification-matrix.md:43`; `docs/user/supported-versions.md:26` | #554 | No round of the Subtitles tabs and the search screen with content. Matrix says Unverified. |

### Wanted, Browse, History

| Bazarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Wanted movies and episodes with the missing languages | Wanted tab, movies and episodes chips, coloured rows with "Missing: en, fr", 50 a page, "Show more", refresh, opens the title. | Done | `lib/src/screens/wanted_board.dart`; `list_controllers.dart` `WantedController`; `test/contract/wanted_test.dart`; `test/widget/subtitle_screens_test.dart`; `test/widget/wanted_board_test.dart` | none | |
| Forced and hearing-impaired worded | A language reads "en (forced)", "en (hearing impaired)". | Done | `lib/src/screens/labels.dart`; `subtitle_screens_test.dart` | none | |
| Wanted total, coloured rows | The tab says "3 movies are missing subtitles" from Bazarr's `total`, or "50 of 120 loaded" while more remain. Rows are tinted and badged in words and an icon: Missing N (red), Only forced or hearing impaired missing (amber), Nothing listed as missing (grey); the spoken label starts with the state. | Done | `lib/src/screens/wanted_board.dart`; `wanted_view.dart` `wantedKindOf`; `test/widget/wanted_board_test.dart`; `test/contract/wanted_test.dart`; decision 2026-12-10-bazarr-wanted-search | #545 | The colours are the shared item-state palette; no new colour. |
| Search from a Wanted row; search several | A button per missing language on each row, named for TalkBack with the title and the language, asks first and names the cost (every provider, daily limits, sent once). Select titles (at most 10 titles and 20 requests) and one confirmation that counts the requests; they go one after another, each once; a request with no answer stops the run and is never sent again; the result lists requested, refused, no answer, not sent and left out per title and language. | Done | `lib/src/screens/wanted_board.dart`; `wanted_batch.dart`; `wanted_view.dart` `SearchRun`; `title_actions.dart` `searchWanted`; `test/unit/wanted_view_test.dart`; `test/widget/wanted_board_test.dart` | #545 | "Requested" means Bazarr took the request, not that a subtitle was found: the answer of `PATCH` says nothing more. Each search can take minutes (#557). |
| Browse movies and series, with missing counts | Browse tab: movies and series, coloured board (below), opens the title or the series' episodes. | Done | `subtitle_tabs.dart`; `list_controllers.dart` `TitlesController`; `test/contract/browse_test.dart` | none | |
| Coverage as a coloured board; summary, sort, filter, name box | Rows tinted and badged Complete, Missing N, No language profile or No episode files, in words and icons; series bar with "3 of 4 episodes have every subtitle"; summary chips that filter (honest about the titles loaded); sort by name, most missing, last aired; Unicode-folded name box; total shown; sort and filter kept. | Done | `lib/src/screens/browse_board.dart`; `browse_view.dart`; `test/widget/browse_board_test.dart`; `test/unit/browse_view_test.dart`; `test/contract/browse_test.dart` | none | Counts cover the titles loaded (50 a page); decision 2026-12-09-bazarr-browse-board. |
| A title without a language profile (never searched) | Read from `profileId`: shown as No language profile (orange, icon and words), counted and filtered in the summary. | Done | `bazarr_records.dart` `_hasProfile`; `browse_view.dart` `coverageOf`; fixture `1.6.2/series_no_profile.json` | none | |
| Series, then its episodes, with files and missing | The series screen lists episodes with missing languages and file counts; opens an episode. | Done | `lib/src/screens/subtitle_series_screen.dart`; `browse_test.dart` | none | |
| History of subtitle events for movies and episodes | History tab: description, language, provider, score, Bazarr's time text; paged. | Done | `subtitle_tabs.dart:104-122`; `list_controllers.dart` `HistoryController`; `test/contract/history_test.dart` | none | Time shown as Bazarr gives it (spec line ~442). |
| History action badges, blacklisted and upgradable tags, filters, a title's own history | Coloured badge with icon and words per action, Blacklisted and Can be upgraded tags, filters by action, language and provider on the loaded events, and the last 10 events on the title screen. | Done | `history_event_tile.dart`; `history_filter.dart`; `bazarr_records.dart` `historyRecord`; `test/contract/history_test.dart`; `test/widget/history_test.dart` | none | Filters cover only the loaded events; says so. |
| History statistics | Not offered. | Missing | `history/stats` unread | #546 | Optional, read only. |
| Saved data while Bazarr is down | Lists and screens keep what was read with its age and say why it is old; pull to refresh; nothing is saved on the device. | Done | `read_controllers.dart`; `list_controllers.dart`; `subtitle_screens_test.dart` ("keeps what was read when a refresh fails") | none | The Browse board keeps its last good list and its sort and filter across restarts (`CacheScope` documents); Wanted and History do not. |

### The title screen and its writes

| Bazarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Title screen: missing languages, subtitle files with paths, refresh | Missing languages with a search button each, files with language and path (the end of a long path stays visible), two buttons per file. | Done | `lib/src/screens/subtitle_title_screen.dart`; `labels.dart` `pathText`; `subtitle_screens_test.dart` | none | The server's own path is shown as text only, never changed. |
| The Subtitles block on a movie, series and episode | Missing languages, files and "Manage in Bazarr" on the Radarr and Sonarr screens, for a linked Bazarr; refreshed with the screen. | Done | `apps/arr_client/lib/app/slots/subtitles_slot.dart`; `docs/wiki/Subtitles.md` | none | Tracks inside the video are not listed. |
| Search and download one missing language | `PATCH {movies,episodes}/subtitles` with language, forced, hi; said to be "sent, not done"; sent once; no answer is never repeated. | Done | `title_actions.dart`; `bazarr_api.dart`; `test/contract/search_test.dart`; `subtitle_screens_test.dart` ("says an automatic search was sent, not done") | none | A one-line note on provider limits is on the title screen. Waits up to 5 minutes (#543), says so while waiting and that leaving the screen does not cancel it; real durations not measured. |
| Manual search of the providers | A search screen: one request (up to 2 minutes), candidates with provider, language, score, what matches and what does not; an empty answer is worded; search again on a tap. | Done | `subtitle_search_screen.dart`; `bazarr_api.dart:7,74`; `search_test.dart` | none | Truthful: "The providers offered no subtitles" (a throttle shows as the server's text, #226). The cost note is on the title screen, see the next row. |
| What a search costs | One line on the title screen: every provider Bazarr has is asked, some limit searches and downloads per day, and the app searches only when asked, once. | Done | `bazarr_en.arb` `searchCostNote`; `subtitle_title_screen.dart`; `subtitle_screens_test.dart` ("says on the title screen what a search costs") | none | One line on the title screen. |
| Download a chosen candidate | `POST providers/*` with the provider, token and `original_format`; once per candidate, a refused one can be tried again, an unknown one cannot; said to be "requested". | Done | `title_actions.dart` `downloadSubtitle`; `subtitle_search_screen.dart`; `test/contract/download_test.dart`; `subtitle_screens_test.dart` | none | Asks first when a file of the same language and flags is listed or the list is unknown, saying "may replace". Bazarr names files by flags and may have a single-language setting, so no question is not a guarantee. |
| Synchronize a file | Confirmation, `PATCH subtitles?action=sync`, said to be "requested"; the file must still be listed. | Done | `title_actions.dart`; `bazarr_en.arb` `syncConsequence`; `test/contract/files_test.dart` | none | The confirmation says in place, no copy, cannot be undone. Waits up to 5 minutes (#543); real durations not measured. |
| Delete a subtitle file | Confirmation naming the file and "This cannot be undone", `DELETE`, one-shot, the file must still be listed, list reloaded. | Done | `title_actions.dart:47-72`; `files_test.dart`; `subtitle_screens_test.dart` ("deletes only the file confirmed, naming it") | none | Run on 1.5 and 1.6 in round 2. |
| One change at a time, unknown outcome never repeated | A title takes one request at a time, also after leaving; an answer lost is marked "may still be running", refresh to see; never re-sent. | Done | `lib/src/screens/requests.dart`; `request_note.dart`; `subtitle_screens_test.dart` ("sends one change of a title at a time, also after leaving") | none | |
| Writes limited to the allow-list | Four kinds of write (search, download, delete, sync) with exact parameters; everything else refused and tested as refused. | Done | `packages/modules/bazarr/test/allow_list.dart`; `test/contract/allow_list_test.dart` | none | FR-019. |
| Secrets kept out | No setting, provider account or key is requested; logs carry only the error type. | Done | `bazarr_source.dart` `guard`; `allow_list.dart` (no `system/settings`) | none | Replayed on a real server in #554. |
| Upload a subtitle file | Not offered; no multipart request. | Missing | `bazarr_api.dart` (form bodies only) | #553 | Owner decision; adds a file. |
| Translate; extract an embedded track | Not offered. | Missing | `PATCH subtitles` `translate`, `extract` unused | #553 | Owner decision; translate sends the text to an outside service. |
| In-place edits (remove hearing-impaired tags, fix OCR, fix upper case, reverse right-to-left, common) | Not offered. | Out of scope | allow-list admits `sync` only | none | Own choice: rewrite the file in place with no undo, rarely wanted on a phone. |
| Delete or search from a bulk "mass editor" | Not offered. | Out of scope | | none | Bazarr's bulk actions are configuration and runs; own choice. |

### Providers, blacklist, profiles, system

| Bazarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Providers status: good or throttled until | Providers screen from the Subtitles page and from an empty manual search: coloured badge, icon and word (Good, Throttled with Bazarr's reason and retry, Not working, Status unknown), throttled first, read only. | Done | `packages/modules/bazarr/lib/src/screens/providers_screen.dart`; `lib/src/models/provider_status.dart`; `test/contract/providers_test.dart`; `test/widget/providers_screen_test.dart`; `docs/decisions/2026-12-09-bazarr-providers-status-read-only.md` | none | Only name, status and retry are read. Fixture of 1.6.2 only; 1.5.x not recorded. |
| Reset the throttled providers | Not offered. | Out of scope | | none | Own choice: it changes server state and invites more requests to providers that asked Bazarr to stop. |
| Provider accounts and settings | Not offered. | Out of scope | constitution principle I; FR-019 | none | Passwords and tokens; never requested. |
| Blacklist, read | A Blacklist tab for movies and episodes: title, language (forced and hearing impaired worded), provider and time as Bazarr gives it; read only, says it is changed in Bazarr; an entry opens its title (an episode entry opens its series, Bazarr gives no episode id). | Done | `packages/modules/bazarr/lib/src/screens/subtitle_tabs.dart`; `lib/src/models/bazarr_records.dart`; `test/contract/blacklist_test.dart`; `test/widget/blacklist_screen_test.dart`; `docs/decisions/2026-12-10-bazarr-blacklist-read-only.md` | none | `subs_id` is never read. Bazarr 1.6.2 answers 500 to a paged `movies/blacklist` (see the decision), so movies are one read. Fixture of 1.6.2 only. |
| Blacklist, add and remove | Not offered. | Missing | | #552 | Owner decision: adding deletes the file; removing all re-opens bad subtitles. |
| Language profiles, read; a title's profile | Language profiles screen from the Subtitles page: each profile with its languages (forced and hearing impaired in words and icons), cutoff in words and the movies and series that use it (counted among the titles loaded, says so); the profile is named on a Browse row, a movie, a series and an episode (through its series) from the `profileId` already sent, with no request per row. | Done | `packages/modules/bazarr/lib/src/screens/profiles_screen.dart`; `profile_line.dart`; `lib/src/models/language_profile.dart`; `test/contract/profiles_test.dart`; `test/widget/profiles_screen_test.dart`; `docs/decisions/2026-12-10-bazarr-language-profiles-read-only.md` | none | Only the number, name, languages and cutoff are read; the word lists are not. Fixture of 1.6.2 only. The cutoff 65535 as "any" comes from Bazarr's code, not a run. |
| Edit or assign a language profile | Not offered. | Out of scope | constitution principle I; FR-019 | none | A title's profile change is own choice, same reasoning. |
| Health | `system/health` is read as a `HealthProvider` (no disk space); the problems show on Home, the service page and the instance status, as plain text, with the instance's tile turning amber. | Done | `packages/modules/bazarr/lib/src/adapters/health.dart`; `docs/decisions/2026-12-10-bazarr-service-page-tile-and-health.md` | #548 | No notification is offered for it. |
| Service page and Home tile with counts | The page shows the movies and episodes without subtitles (totals of a one row read), the Sonarr and Radarr versions Bazarr reports (or that one is not connected) and shortcuts to Wanted, History, Browse and the providers; the tile shows the two counts. | Done | `apps/arr_client/lib/features/home/dashboard/subtitle_dashboard.dart`; `service_tiles_data.dart`; `docs/design/service-tiles.md` | #548 | The versions are on the page, not the tile. |
| Status, tasks, jobs, updates, logs | The shared status, tasks, updates and events screens, read only: versions of Bazarr, Sonarr and Radarr, Python, time zone and start time (no directory is shown, owner decision); the scheduled tasks (Bazarr's own words for the interval and the next run) and the jobs queue with state, colour, icon and progress; the releases (a version missing from the list is compared with the newest by number); the log lines with a level filter, read once, kept in memory (newest 2000) and paged on the phone. Every text goes through one shared redaction of keys, addresses, emails, hosts, paths and tokens, and is cut to a length. No root folders, no disk space. | Done | `packages/modules/bazarr/lib/src/adapters/system.dart`; `lib/src/models/system_records.dart`, `redaction.dart`; `test/contract/system_test.dart`, `system_log_test.dart`, `allow_list_test.dart`, `test/unit/redaction_test.dart`; `apps/arr_client/test/features/status/bazarr_system_test.dart`; `docs/decisions/2026-12-10-bazarr-system-pages-are-the-shared-screens.md` | none | Fixtures of 1.5.0 and 1.6.2 (1.5.0 has no `system/jobs`: the jobs list is empty there). Bazarr answers the whole log in one read, so a page is cut on the phone. Running a task and acting on a job stay out of scope (next row). |
| Run a task, backups, restart, shutdown, update | Not offered. | Out of scope | FR-019; constitution principle I | none | A task such as "search all missing" asks every provider for every wanted title. |
| Settings pages, Sonarr and Radarr connections inside Bazarr | Server configuration. | Out of scope | constitution principle I; FR-019 | none | |
| Notifications | Bazarr offers none to the app; none is sent. | Out of scope | `docs/wiki/Notifications.md` | none | |
| Calendar, queue, library editing | Bazarr has none of its own. | Out of scope | | none | |
| iCal feed address | Not offered. | Out of scope | owner decision: no iCal address | none | |

### Look and access

| Bazarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Graphic, colourful state | Browse and Wanted are coloured boards (state tint, edge, badge, icon and words from the shared palette); History rows carry a coloured action badge; no artwork. | Partial | `browse_board.dart`; `wanted_board.dart`; `docs/design/state-colours.md` | #546 | Owner direction. |
| Accessibility of the Subtitles screens | Labelled buttons naming the file or language; headings; live regions for the request note; tested at 320 dp and 200% text, tab and chip labels whole to 300%. | Partial | `subtitle_screens_test.dart` (lines 387-420) | #554 | TalkBack on a device was not tried; three themes are not each tested. |

## 5. Open issues

- P1: #554.
- P2: #546.
- P3: #552 (owner decision), #553 (owner decision).

Owner decisions to record: whether the blacklist may be changed (#552), whether upload, translate and extract are in (#553), and whether the own-choice exclusions above stand (reset of providers, a title's profile, in-place file edits). The audit followed the constitution and called the rest "own choice".

## 6. Verification: what is not verified

Bazarr is unverified as a service of its own. Real Bazarr 1.5.3 and 1.6.2 were used only through the Subtitles block of Sonarr and Radarr, with made-up subtitle files and no reachable provider, so no subtitle was ever found or downloaded and the search results screen was never seen with results. The Subtitles tabs, the title screen on a server with content, TalkBack and 300% text on a device were not run. Every Done row rests on code and on tests against fakes or the fixtures.
