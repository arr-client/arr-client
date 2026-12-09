# Prowlarr parity: what Prowlarr does, what the app does, what is left

Status: product owner reading of `main` at 805d572d (2026-12-09). Nothing was run for the reading itself, on a device or against a server, and Prowlarr was not built or started: every row was checked by locating the code, and the test that covers it where there is one. Where a row says Done, the files named were found; the tests run against fakes and against recordings of Prowlarr 3.1.0.5799 (`packages/modules/prowlarr/test/fixtures/3.1.0.5799`, names and addresses redacted), not against a phone and not against a real server during this audit.

## 1. How this was made

- Upstream read: the source of [Prowlarr/Prowlarr](https://github.com/Prowlarr/Prowlarr) on `develop` at 32534680 (2026-12-08): `src/Prowlarr.Api.V1` (`Search/SearchController.cs`, `Search/SearchResource.cs`, `Search/ReleaseResource.cs`, `Indexers/*`, `Applications`, `History`, `ProviderControllerBase.cs`) and `src/NzbDrone.Core/Download/DownloadService.cs`. The latest release is v3.1.0.5799 (2026-11-23), the version the module names as tested. The files were fetched as untrusted text into a scratch directory and only read.
- Source read here: `packages/modules/prowlarr` (module, adapter, models, screens, contract and widget tests, fixtures), `packages/servarr` (`textSearch`, `grab`), `packages/ui` (release rows), the Prowlarr entries of `apps/arr_client/lib` (More and service page shortcuts), `docs/` (wiki Indexer-search, verification matrix, supported versions, release checks, design), `specs/001-arr-companion-app` (story 11, FR-052) and the constitution.
- The format and the status words are those of [readarr-parity.md](readarr-parity.md): Done (the code on `main` delivers the row), Partial (some of it is on `main`; the Note says what is not), Missing (nothing on `main`), Out of scope (an owner decision or FR-019 and constitution principle I; the Note cites it).
- Rule for scope: the app is for using the services. Constitution principle I and FR-019 forbid creating or editing "indexers, download client definitions, notification connections ... system settings". Spec story 11 and FR-052 ask for exactly "indexer search with filters, grabbing, and read-only indexer status". So adding, editing, deleting, enabling, disabling and testing indexers, and everything under Prowlarr's Settings, is out of scope; reading more of what Prowlarr knows (statistics, history, applications, download clients, tags, system pages) is in scope when nothing secret is shown. No path editing and no file moving (decision 2026-12-05); no iCal address.
- Every Missing and Partial row names the story that carries it (opened with this document).

## 2. Summary

| Status | Rows |
|---|---|
| Done | 30 |
| Partial | 4 |
| Missing | 5 |
| Out of scope | 11 |
| Total | 50 |

Left, in one place:

- P1: grab refusals worded truthfully (a download client's refusal is called an indexer failure); a real-server round of Prowlarr 3.1.0.5799 and the minimum 1.0 with release notes, wiki and device checklist (the module is Unverified).
- P2: the indexers list should survive an unreadable status and not call a paused indexer "Turned on"; indexer statistics; history; a Prowlarr service page with counts; search types and result facts.
- Already there: connection and version checks, indexer list with enabled, paused and last failure, search across indexers with category and indexer filters, sorted results, one-shot grab with an unknown outcome never repeated by itself, health on Home and notifications, secrets kept out of logs, and two writes only (the grab and the bulk grab).

## 3. What Prowlarr is, for the app

- Prowlarr manages indexers and syncs them to Sonarr, Radarr, Lidarr and Readarr (the applications). It also searches its indexers itself and hands a result to a download client (`POST search`).
- The search is `GET search` with `query`, `type` (default `search`; Prowlarr's own page also uses the movie, TV, audio and book types), `categories`, `indexerIds`, `limit` and `offset` (`SearchResource.cs`). Any failure that is not a `SearchFailedException` is logged and answered as an empty list (`SearchController.cs` `GetSearchReleases`), so "no results" cannot be told from "every indexer failed"; the app's text already says so.
- A grab is `POST search` with `guid` and `indexerId`, and optionally `downloadClientId`. The release must still be in Prowlarr's cache or the answer is 404. A download client that rejects the release answers 409 "Download client rejected release: ..."; a failure to fetch from the indexer is also 409 "Getting release from indexer failed". A missing or unreachable download client throws `DownloadClientUnavailableException` / `DownloadClientException`, which `SearchController` does not catch, so the answer is a 500 (`DownloadService.cs`). A grab updates the indexer's status (success or failure) on the server.
- A search queries every chosen indexer; many indexers count queries and grabs against a daily limit.
- Reads the app does not use yet: `history/indexer`, `tag`, `system/task`, `update`, `log`. `applications` and `downloadclient` carry secrets in their `fields` (API keys, passwords); the app reads them but keeps only name, kind, sync level, enabled, tags, protocol and priority (`GET applications` is plural on 3.1.0.5799).
- Writes the app must not make (constitution I): `POST/PUT/DELETE indexer`, `indexer/test`, `indexer/testall`, `indexer/bulk`, `application`, `downloadclient`, `notification`, `indexerProxy`, `config/*`, `command` (including the applications sync).

## 4. Feature by feature

### Connection and versions

| Prowlarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Connect with the API key, name and version | Probe `api/v1/system/status`, port 9696, key in `X-Api-Key`; `appName` must be Prowlarr. | Done | `packages/modules/prowlarr/lib/prowlarr_module.dart` (`probe`, `_readStatus`); `test/contract/probe_test.dart` | none | |
| Failure classes | Wrong service, rejected key, proxy page, rejected host name, no answer, no v1 interface. | Done | `prowlarr_module.dart` `_classify`; `probe_test.dart` | none | |
| Minimum 1.0, newer than tested | Older refused, newer allowed with a notice. | Done | `prowlarr_module.dart` `_minimumVersion`, `_testedVersion`; `probe_test.dart` | none | Only 3.1.0.5799 is recorded. The minimum 1.0 was never seen; see the last row of this section. |
| Contract recordings of a real server | Recorded 3.1.0.5799 status, health, indexers, categories, indexer status, search and five grab outcomes, with names, addresses and keys redacted. | Done | `test/fixtures/3.1.0.5799`; `test/contract/*` | none | `docs/verification-matrix.md` says "Fake servers only"; the fixtures are recordings. The recordings of a failed grab have their messages redacted, so the real wording of a 409 and a 500 is not in the repository. |
| Real-server round, release notes, wiki, device checklist | None: Prowlarr is Unverified in the matrix and in supported versions; `docs/release-checks.md` has no Prowlarr section and no round ran the screens. | Missing | `docs/verification-matrix.md` (Prowlarr row); `docs/user/supported-versions.md` | #523 | Needed for a release. |

### Indexers

| Prowlarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| List of indexers: name, protocol, on or off | An Indexers tab with each indexer's name, Torrent or Usenet, and Turned on or Turned off in Prowlarr (icon and words). | Done | `lib/src/screens/indexers_tab.dart` `_IndexerRow`; `adapters/indexer_search.dart` `indexers`; `test/contract/indexers_test.dart`; `test/widget/indexer_screen_test.dart` | none | |
| Paused after failures, with the time; last failure | "Paused after failures until day, time" while the pause is in the future; the last failure time; times in the device's zone. | Done | `indexers_tab.dart`; `models/indexer_records.dart` `indexerFailures`; `indexers_test.dart` | none | The tab says that Prowlarr reports failures only for indexers it has paused. |
| Paused is not "on" | A paused indexer reads as Paused with its time (orange, pause icon); Turned on is only for one that is on and not paused; Turned off wins over both. | Done | `lib/src/screens/indexers_view.dart` `indexerStateOf`; `indexers_tab.dart` `_IndexerRow`; `test/widget/indexer_screen_test.dart`, `indexers_board_test.dart` | none | Decision 2026-12-09 (#514). |
| The list when the status cannot be read | The indexers are listed with a warning line and a retry button; a status record without a whole-number `indexerId` is skipped; the search filter still offers the indexers. | Done | `adapters/indexer_search.dart` `indexers`; `models/indexer_records.dart`; `indexer_screen_test.dart` | none | Decision 2026-12-09 (#514). |
| Status colours, the board look | Each row is tinted, edged and badged by its state (Turned on green, Paused orange, Turned off grey) from the shared palette (`ItemStateColors`), with icon and words, in light, dark and true black. | Done | `lib/src/screens/indexers_tab.dart` `_IndexerRow`; `test/widget/indexers_board_test.dart`; `docs/design/state-colours.md` | none | Owner direction: graphic, colourful. |
| Indexer facts: privacy, priority, tags, what it serves | Protocol, privacy (Public, Semi-private, Private), priority, the kinds it serves (Movies, TV, Audio, Books) read from the category numbers the server sent, and tag names. | Done | `models/indexer_records.dart` `_indexer`, `_content`; `indexers_tab.dart`; `test/contract/indexers_test.dart` | none | App profile and language are not shown: the app has no list of profiles to name the first, and the second says little. Nothing from `fields`, addresses or keys is read (`secrets_test.dart`). |
| Summary: how many on, off, paused; sort; find by name | A summary of All, Turned on, Paused and Turned off whose figures filter the list; sort by name, priority or state; a name box; the sort and the state filter are kept for next time. | Done | `indexers_tab.dart` `_Summary`, `_SortChoice`, `_NameBox`; `screens/indexers_view.dart`; `indexers_board_test.dart` | none | The typed name is not kept. |
| Saved data while the server is down | The last good list is kept on the device with its age and shown, with the reason it is old, when Prowlarr cannot be read. | Done | `search_controller.dart` `IndexersController`; `models/indexer_cache.dart`; `packages/core/lib/src/cache/cache_scope.dart` (`readDocument`, `writeDocument`); `indexers_board_test.dart` | none | Only the app's own facts are kept, never the server's answer. Search results are not kept by design (the screen says so). |
| Indexer settings, API keys and cookies not shown or kept | The full `indexer` answer is read and only the safe facts are kept: id, name, protocol, on or off, privacy, priority, what it serves, pages, and the pause and failure times. The last list and the sort choice are saved on the device as the app's own record of those facts (table `cache_documents`); no `fields`, address, key or cookie is read or saved. | Done | `test/contract/secrets_test.dart` ("reading the indexers leaves no trace of their settings", "the kept copy of the indexers carries no setting"); `models/indexer_records.dart`; `models/indexer_cache.dart` | none | The saved copy goes with the cache when it is cleared. |
| Add, edit, clone, delete an indexer; schema; bulk edit | Not offered. | Out of scope | constitution principle I; FR-019 | none | |
| Turn an indexer on or off; test one or all | Not offered. | Out of scope | constitution principle I; FR-019 | none | `indexer/test` and `testall` post the whole indexer definition and change the status the server keeps; enabling and disabling is an edit of the indexer. The owner may reverse this; see section 5. |
| Indexer proxies, indexer tags and app profiles as settings | Not offered. | Out of scope | constitution principle I | none | |

### Search and grab

| Prowlarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Free-text search over the indexers | A Search tab: a term, searched only when asked, one request, up to 2 minutes, blank term refused before any request. | Done | `lib/src/screens/search_tab.dart`; `adapters/indexer_search.dart` `search`; `test/contract/search_test.dart`; `indexer_screen_test.dart` | none | Always `type=search`. |
| Filter by indexer and category | A filter sheet with enabled indexers and every category and subcategory; nothing chosen means everything. | Done | `search_filter_sheet.dart`; `search_controller.dart` `SearchFilters`; `search_test.dart` | none | |
| Search type and ids (movie, TV, audio, book; imdb, tmdb, tvdb) | Not offered; only the plain text search. | Missing | `adapters/indexer_search.dart` (`'type': ['search']`); `test/allow_list.dart` | #516 | Prowlarr's `type` is read by `SearchResource` and `Newznab` requests. |
| Result rows: title, indexer, protocol, size, age, peers | A shared release row; sort by server order, title, indexer, size, age, seeders. | Done | `packages/ui/lib/src/releases/release_row.dart`; `search_tab.dart` `_Results`; `search_test.dart` ("carry what the list shows and sorts by") | none | |
| Result facts: categories, files, grabs, indexer flags, publish date | Not shown. | Missing | `packages/servarr/lib/src/manage/release_record.dart`; `ReleaseResource.cs` | #516 | The info page link is not opened; see the link row below. |
| Result count, empty and refused search | The count; "No results" with the note that an indexer that fails is left out; a refusal says the chosen indexers may be unavailable. | Done | `search_tab.dart` `_content`; `prowlarr_en.arb`; `indexer_screen_test.dart` | none | Truthful: Prowlarr answers an empty list for most failures. |
| What a search costs | The wording does not say that every chosen indexer is queried, and closing the filter sheet with a change searches again by itself. | Partial | `search_tab.dart` `_filter`; `prowlarr_en.arb` (`searching`) | #516 | Indexers with daily query limits may be used up. |
| Stale results | Results being replaced cannot be grabbed; an expired result (404) says to search again. | Done | `search_tab.dart` (`onGrab: isStale ? null`); `indexer_screen_test.dart`; `grab_test.dart` | none | |
| Grab one result | After a confirmation, `POST search` with `guid` and `indexerId`, and `downloadClientId` only when a client was chosen; the answer is worded as accepted by Prowlarr, not as a download started. | Done | `adapters/indexer_search.dart` `grab`; `packages/servarr/lib/src/manage/servarr_manage.dart` `grab`; `lib/src/screens/grab_result.dart`; `test/contract/grab_test.dart` | none | A write on the allow-list (`test/allow_list.dart`). |
| Grab is one-shot; an unknown outcome is never repeated by itself | Sending and accepted results cannot be grabbed again; an unknown outcome asks "Grab this result again?" first; the grab is sent once. | Done | `grabs.dart` `GrabsController`; `grab_result.dart`; `grab_test.dart`; `indexer_screen_test.dart` | none | |
| Grab refusals worded truthfully | 409 is worded "the indexer did not give Prowlarr the download"; 500 as "no download client". | Partial | `lib/src/screens/grab_result.dart` `describeFailure` | #513 | 409 is also a download client's rejection (a duplicate, for example); 500 is also an unreachable client or any other server fault. |
| Choose the download client of a grab | The confirmation lists Prowlarr's own choice and each turned-on client of the result's protocol, read through the safe client models (never `fields`); the choice is named in the answer. A client of another protocol or a turned-off one is never offered, though Prowlarr 3.1.0.5799 accepts a mismatched one. | Done | `lib/src/screens/grab_result.dart` `_ClientChoice`; `screens/result_filter.dart` `clientsFor`; `test/widget/grab_tools_test.dart`; `test/contract/grab_test.dart` | none | `ReleaseResource.DownloadClientId`; `docs/decisions/2026-12-09-prowlarr-result-filters-client-choice-and-bulk-grab.md`. |
| Grab several results | Select mode, at most 10 results, one confirmation with the titles and the clients, one `POST search/bulk`, then a list of what Prowlarr accepted, did not report and could not be told of; an unknown outcome is never sent again. Prowlarr's bulk takes no client, so none is chosen. | Done | `lib/src/screens/grab_many.dart`; `grabs.dart` `grabMany`; `servarr_manage.dart` `grabBulk`; `test/contract/grab_many_test.dart`, `grab_batch_test.dart`; `test/widget/grab_tools_test.dart` | none | Recorded partial, refused and missing-indexer answers of 3.1.0.5799. |
| Filter and search the results on the device (protocol, words) | Protocol chips (all, Torrent, Usenet) and a words box over the found results, in the title or indexer; nothing is requested. | Done | `lib/src/screens/result_filter.dart`; `result_tools.dart`; `test/widget/grab_tools_test.dart` | none | |
| Open or copy the download link, magnet link or info page | Not offered. | Out of scope | owner rule: secrets are never shown or kept; `test/contract/secrets_test.dart` | none | The download and magnet addresses carry the indexer key or the app's key. An info page without a key could be a later story. |
| Accessibility of search and indexers | Labelled controls; a state is an icon and words; tested at 320 dp and 200% text, tab labels and filter labels whole. | Partial | `indexer_screen_test.dart` ("fits large text on a small phone and is labelled", "shows the whole of each tab label") | #523 | 300% text and TalkBack on a device were not tried; light, dark and true black are not each tested. |

### Statistics, history and applications

| Prowlarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Indexer statistics: queries, grabs, failures, response time, by indexer, user agent, host | Not offered (`GET indexerstats`). | Missing | `test/allow_list.dart` | #517 | |
| History: grabs, queries, RSS syncs, authentications; failed ones | Not offered (`GET history`, `history/indexer`). | Missing | `test/allow_list.dart` | #518 | |
| Applications and their sync | A Setup tab lists each application with kind, sync level, on or off, tags and a health problem that names it. | Done | `lib/src/screens/setup_tab.dart`; `models/setup_records.dart`; `test/contract/setup_test.dart`, `secrets_test.dart` | none | `GET applications` (plural) carries API keys in `fields`: only name, kind, sync level, enabled and tags are kept. |
| Download clients | The Setup tab lists name, protocol, on or off and priority. | Done | `setup_tab.dart`; `setup_records.dart`; `setup_test.dart` | none | `GET downloadclient` carries passwords in `fields`, never read. The grab error still names none (#513, #522). |
| Tags | The Setup tab lists each tag with what uses it, and the Indexers tab shows an indexer's tags. | Done | `setup_tab.dart`; `indexers_tab.dart`; `setup_test.dart` | none | `GET tag/detail`. |
| Health | Read only, on Home, the service page and notifications; no disk space asked. | Done | `prowlarr_module.dart` (`ServarrHealth`, `providesDiskSpace: false`); `test/contract/health_test.dart` | none | |
| Notifications: health problems | Shared engine fed by health. | Done | `docs/wiki/Notifications.md`; `packages/core/lib/src/background/notification_engine.dart` | none | |
| Service page and Home tile | A tile with health and a More shortcut to Indexer search; no counts, no dashboard. | Partial | `apps/arr_client/lib/features/home/service_page.dart`; `docs/design/service-tiles.md` | #519 | |
| Status, tasks, updates, logs (System pages) | The Status entry of the service page and the shared four screens (status, tasks, updates, events) through `ProwlarrSystemAdapter`; no root folders or disk space; log lines redacted. | Done | `packages/modules/prowlarr/lib/src/adapters/system.dart`; `test/contract/system_test.dart`; `apps/arr_client/test/features/status/prowlarr_system_test.dart` | #521 | |
| Writes limited to the allow-list | Two writes, the grab and the bulk grab (`guid`, `indexerId`, and for one grab `downloadClientId`); every other write is refused and tested as refused. | Done | `test/allow_list.dart`; `test/contract/allow_list_test.dart` ("lists two writes, the grab and the bulk grab") | none | FR-019. |
| Applications sync command, backup, restart, shutdown, update, log files | Not offered. | Out of scope | FR-019; constitution principle I | none | `ApplicationIndexerSync` changes other apps' configuration. |
| Settings pages, indexer and application setup, notifications connections, proxies | Server configuration. | Out of scope | constitution principle I; FR-019 | none | |
| The Torznab and Newznab address of an indexer, and the app's own proxy feed | Not offered. | Out of scope | FR-019; the address carries the key | none | |
| Calendar, Wanted, library, queue | Prowlarr has none. | Out of scope | none | none | |
| Disk space | Prowlarr reports none. | Out of scope | `prowlarr_module.dart` | none | |
| Add to the library or a request from a result | Prowlarr results carry no library item; the services do their own searches. | Out of scope | constitution principle I | none | |
| iCal feed address | Not offered. | Out of scope | owner decision: no iCal address | none | |

## 5. Open issues

- #513 (P1): grab refusals worded truthfully.
- #523 (P1): verify Prowlarr on a real server; release notes, wiki, device checklist. Last, after the others.
- #514 (P2): the indexers list survives an unreadable status; a paused indexer is not "Turned on".
- #516 (P2): search types, result facts and an honest note on what a search costs.
- #517 (P2): indexer statistics.
- #518 (P2): history.
- #519 (P2): a Prowlarr service page and Home tile with counts.

Owner decision to record: whether turning an indexer on or off, or testing one, stays out of scope (constitution I says it does). The audit followed the constitution.

## 6. Verification: what is not verified

Prowlarr is Unverified. The recordings are of 3.1.0.5799; no real server was run for the module, no screen was opened on an emulator or a phone, and no TalkBack pass was made. The minimum 1.0 has no recording at all. The wording of a failed grab (409, 500) was redacted in the recordings, so it rests on the Prowlarr source read here. Every Done row about a screen rests on code and on tests against fakes or the recordings.
