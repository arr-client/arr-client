# Radarr gap audit

What the spec asks of Radarr, set against what the code and tests have, so that the owner can see what
is missing before Radarr is declared complete. It follows the way Sonarr was finished: the
[verification matrix](verification-matrix.md) row, the [spec](../specs/001-arr-companion-app/spec.md),
the [plan](../specs/001-arr-companion-app/plan.md), the
[data model](../specs/001-arr-companion-app/data-model.md), the
[contracts](../specs/001-arr-companion-app/contracts/) and the
[tasks](../specs/001-arr-companion-app/tasks.md).

Taken at commit e73e34e (main, 2026-12-04). Nothing here was run: it is a reading of the code, the
fixtures and the tests, plus `gh issue list`. A claim names its file, so that it can be checked. Paths
are from the repository root; `radarr/` is `packages/modules/radarr/`.

## Verdict

Every Radarr feature the spec lists is built, and each has contract or widget tests against recorded
Radarr 7.0.3.10918 values (some written by hand, listed in the plan's Complexity Tracking). Three
things stand between this and "complete", the way Sonarr was:

1. **No real-server check, and no fixtures below 7.0.3.** The matrix row Radarr 5.6 is Unverified with
   no evidence (task T082 is open). No fixture of 5.6 exists ([#236](https://github.com/arr-client/arr-client/issues/236)).
2. **One wrong state** that Sonarr fixed in #213: a finished download that cannot be imported makes a
   movie read "Downloading" ([#235](https://github.com/arr-client/arr-client/issues/235)).
3. **No widget-level accessibility check** of the movie screen, which Sonarr got in #204
   ([#237](https://github.com/arr-client/arr-client/issues/237); task T159 is open).

What cannot be checked here and is not claimed: real Radarr 5.6 or 7.x behaviour, a phone, TalkBack.

Counts of the 50 rows of "Requirements and scenarios" (a "Done" with a note, such as shared or fake
only, counts as Done): Done 40, Partly 2, Missing 3 (two verification rows, and collections, which the
spec does not ask for), N/A 5. The 12 rows of "Compared with Sonarr": Done 5, Missing 3, N/A 4.

## Requirements and scenarios

Ids are those of the spec: `USn-m` is acceptance scenario m of user story n; `FR-`, `SC-` and the edge
cases are named as in the spec. Status: **Done** (built and tested), **Partly**, **Missing**, **N/A**
(not Radarr's, or generic code with nothing of Radarr's in it). "Shared" means code in `apps/arr_client`,
`packages/core`, `packages/servarr` or `packages/ui` that the module only feeds, tested there with
fake modules; Radarr's own feed is tested in the module. Tests are named by file and, where useful, line.

### Connections (story 1)

| Id | Requirement | Status | Evidence, or what is missing |
|---|---|---|---|
| US1-1, FR-001, FR-003 | Add, test, save; name and version | Done | `radarr/lib/radarr_module.dart` (`probe`, `_readStatus`, descriptor: API key in `X-Api-Key`, port 7878); `radarr/test/contract/probe_test.dart` (descriptor, success); `apps/arr_client/integration_test/connect_test.dart` (fake Radarr) |
| US1-2, FR-007, SC-008 | Failure classes | Done | `radarr_module.dart` `_classify` (HostRejected on the 400 "Invalid Hostname" page, WrongService on 404 or another `appName`, ProxyInterception on a web page); `probe_test.dart` groups wrong service, authentication, proxy page, rejected host name, other failures |
| US1-8, FR-008 | Newer than tested: notice. Older than the minimum: refusal | Done | `_minimumVersion` 5.6, `_testedVersion` 7.0.3.10918; `probe_test.dart` group "version" (lines 211-274) |
| US1-3 to 7, 9, 10, FR-002, 4 to 6 | Certificates, profiles, disabling, rejected key, permission | N/A | Generic, in core and the app (`apps/arr_client/test/features/onboarding`, `profiles`; `connect_test.dart`); nothing of Radarr's |

### Library and detail (story 2)

| Id | Requirement | Status | Evidence, or what is missing |
|---|---|---|---|
| US2-1, FR-010 | Poster grid with each movie's state: downloaded, missing, unreleased, unmonitored, downloading | Partly | `radarr/lib/src/models/movie_record.dart` `movieState` (file, monitored, server's `isAvailable`); `radarr/lib/src/adapters/queued_movies.dart`; tests `radarr/test/contract/library_test.dart` "state with an empty queue" (332-373), `queue_state_test.dart`. Missing: "Needs attention" is never produced, so a finished download Radarr cannot import reads "Downloading" ([#235](https://github.com/arr-client/arr-client/issues/235)) |
| US2-2 | Filter by state, monitored, quality profile, tag; sort; text filter; remembered | Done (shared) | `apps/arr_client/lib/features/library/library_query.dart`, tests `apps/arr_client/test/features/library/library_query_test.dart`, `library_screen_test.dart`; the module gives `CacheEntry` fields (`adapters/library.dart` `_fetched`) |
| US2-3, FR-011 | Movie detail: overview, year, runtime, genres, certification, ratings, studio, release dates, cast, quality profile, path, file (quality, size, languages, codecs), history | Done | `radarr/lib/src/screens/movie_detail*.dart`; `radarr/test/widget/movie_detail_test.dart` "shows what story 2 lists for a movie" (152); contract `library_test.dart`, `options_credits_test.dart`, `item_history_test.dart`. Not shown, and no scenario asks for it: minimum availability and tags (only the edit sheet shows minimum availability) |
| US2-5, FR-061 | Server unreachable: saved data with its age, actions disabled | Done | `adapters/library.dart` `cachedList`, `cachedItem`; `library_test.dart` group "cache" (446-562); `movie_detail_test.dart` 409-481; `movie_actions_test.dart` 642 ("with saved data only, nothing can be changed") |
| US2-6, edge case | Item deleted on the server: says so, leaves the list | Done | `adapters/library.dart` `item` removes the cache entry on `NotFound`; `radarr_module.dart` `_movieDetail` (`ItemGoneView` for a bad id); `movie_detail_test.dart` 494, 512; `movie_actions_test.dart` 485, 504; `library_test.dart` 391, 540 |
| US2-7, edge case | Same title in two instances: each shows its instance name | Done | `movie_detail_header.dart` `movieOnInstance`; `movie_detail_test.dart` 337 ("reads only from the instance that holds the movie"). No test reads the instance name line itself |
| US2-8 | Clear cached data | N/A | Generic (settings, core cache) |
| FR-011, edge case | Omit rather than invent; unknown values and missing fields still render | Done | `library_test.dart` 183 ("ignores fields and values it does not know"), 192 (optional fields); `movie_detail_test.dart` 547 |
| SC-003, SC-004, edge case | 2,000 movies fast; 10,000 movies usable | Done (fake server) | `apps/arr_client/integration_test/browse_test.dart` (2,000 at 380; "loads 10,000 movies and stays usable" at 415), `tool/gen_large_library.dart`. The library is one unpaged `GET movie` (`radarr/lib/src/api/radarr_api.dart` `movies`); the open [#229](https://github.com/arr-client/arr-client/issues/229) (no limit on a response body) applies |

### Search and add (story 3)

| Id | Requirement | Status | Evidence, or what is missing |
|---|---|---|---|
| US3-1, FR-012 | One search over movie and series servers, in-library items marked | Done | `radarr/lib/src/adapters/lookup.dart` `lookup`, `readCandidate` (existing ref from the lookup's `id`); `radarr/test/contract/lookup_test.dart` 160, 167; `apps/arr_client/integration_test/search_add_test.dart` (fake Radarr) |
| US3-2 | Details before adding | N/A | Generic page (`apps/arr_client/lib/features/search`) |
| US3-3, FR-013 | Add with instance, root folder, quality profile, monitoring option, tags, search now, minimum availability; last choices preselected | Done | `lookup.dart` `addOptions` (movieOnly, movieAndCollection, none), `add`; `add_test.dart` 77-314; shared form `apps/arr_client/lib/features/search/add/add_form.dart:126`, `add_draft.dart:74-78` |
| US3-4 | A failing source gives a notice, others still show | Done (shared) | `apps/arr_client/test/features/search/search_screen_test.dart:404` |
| US3-5 | Added elsewhere meanwhile: says so, offers to open | Done | `lookup.dart` (`libraryId` non-null gives `Conflict`; the server's `MovieExistsValidator` too); `add_test.dart` 337, 401, 413 |
| US3-6 | Request service match by TMDB id | N/A | Radarr gives the TMDB id (`readCandidate` `externalIds`); the matching is Seerr's and the app's |
| collections | A movie's collection | Missing (not in the spec) | The spec does not mention collections. Only the add choice "Movie and collection" exists (`lookup.dart`, `radarr_en.arb`); there is no collection in `Movie`, no collection screen or filter |

### Downloads (story 4)

| Id | Requirement | Status | Evidence, or what is missing |
|---|---|---|---|
| US4-1, FR-020 | Combined queue: progress, time left, quality, client, state | Done | `radarr/lib/src/adapters/activity.dart` `RadarrQueueAdapter.queue`, `radarr_api.dart` (shared client with `includeUnknownMovieItems`); `radarr/test/contract/queue_test.dart`, `activity_test.dart`; `apps/arr_client/integration_test/activity_test.dart` |
| US4-2 | Warnings and errors in full | Done (shared) | `apps/arr_client/lib/features/activity/queue/queue_details_screen.dart`; messages read in `packages/servarr/lib/src/records/queue_record.dart` |
| US4-3, FR-020 | Remove with client removal, block, replacement search; several at once; grab a delayed item | Done | `activity.dart` `remove`, `removeMany`, `grabNow`; `packages/servarr/lib/src/activity/servarr_activity.dart` `_removal`; `activity_test.dart` |
| US4-4, FR-021 | Manual import with matches, rejections, corrections | Done | `activity.dart` `importCandidates`, `reprocess`, `importFiles` (a candidate without a movie is `Validation`); `radarr/test/contract/imports_test.dart`, `import_mapping_test.dart`; warning text for movies [#153](https://github.com/arr-client/arr-client/issues/153) (closed) |
| US4-5, FR-022 | History overall and per movie, newest first; mark as failed | Done | `activity.dart` `RadarrHistoryAdapter` (`history/movie`, `history/failed/{id}`); `activity_test.dart`, `item_history_test.dart`; labels incl. "Download ignored" (#212): `movie_detail_sections.dart` `movieEventLook`, `radarr/test/widget/event_labels_test.dart` |
| US4-6, FR-025 | Blocklist, remove one or several | Done | `activity.dart` `blocklist`, `unblock`; `activity_test.dart`; `apps/arr_client/test/features/activity` |

### Manage items and releases (story 5)

| Id | Requirement | Status | Evidence, or what is missing |
|---|---|---|---|
| US5-1, FR-014 | Monitoring toggle, reverts on refusal with the reason | Done | `radarr/lib/src/adapters/manage.dart` `setMonitored`; `movie_actions_controller.dart`; `movie_actions_test.dart` 195-280; `edit_test.dart` 81-106 |
| US5-2, FR-015 | Automatic search, refresh, rescan with progress | Done | `manage.dart` `RadarrCommandAdapter` (`MoviesSearch`, `RefreshMovie`, `RescanMovie`, each naming its movies); `command_test.dart`; `movie_actions_test.dart` 282-456 |
| US5-3, FR-016 | Interactive search: title, indexer, size, age, quality, languages, seeders, score, rejections; sort and filter | Done | `RadarrReleaseAdapter` (`GET release?movieId=`); `packages/servarr/lib/src/manage/release_record.dart`; `release_test.dart`; shared screen `apps/arr_client/lib/features/library/releases`, tests `apps/arr_client/test/features/library/releases` |
| US5-4 | Grab of a rejected release: reasons repeated, confirm | Done | `release_test.dart` 137 (a release not allowed is sent with `movieId`); shared confirmation in the releases screen |
| US5-5, FR-017, FR-018 | Edit quality profile, tags, minimum availability, nothing else altered | Done | `manage.dart` `edit` over `ServarrClient.edit` (reads the record, sets the changed fields, writes it whole); `edit_test.dart` 123-240 ("keeps every other field"); sheet `apps/arr_client/lib/features/library/manage/edit_sheet.dart` (minimum availability; `tba` kept visible) |
| US5-6, FR-017 | Delete: files or not, import exclusion or not, dialog naming the movie | Done | `radarr_api.dart` `deleteMovie` (both flags always sent); `delete_test.dart` 63-148; `apps/arr_client/lib/features/library/manage/delete_dialog.dart` |
| US5-7 | Bulk edit of monitoring, quality profile, tags | Done | `manage.dart` `bulkEdit` (`movie/editor`, `movieIds`, `applyTags`); `edit_test.dart` 243-310; `bulk_edit_sheet.dart` |
| US5-8 | Changed elsewhere: only the changed fields applied to the current state | Done | `edit_test.dart` 162 ("applies to the movie as the server has it now") |
| FR-017 | Delete one file, with confirmation | Done | `radarr_api.dart` `deleteMovieFile`; `movie_actions.dart` `deleteMovieFile`; `delete_test.dart` 151-181; `movie_actions_test.dart` 526-640 |

### Overview (story 6), notifications (story 12), progress (story 7), subtitles (story 10)

| Id | Requirement | Status | Evidence, or what is missing |
|---|---|---|---|
| US6-1, FR-024 | Calendar of releases in device time | Done | `radarr/lib/src/adapters/overview.dart` (one event per `inCinemas`, `digitalRelease`, `physicalRelease`; a day written as midnight UTC is placed at local midnight, `_day`); `calendar_test.dart` 75-195 (zones, clock-change days) |
| US6-2, FR-023 | Wanted: missing and cutoff unmet; search one, several, all with the count | Done | `overview.dart` `RadarrWantedAdapter` (`monitored=true`, by title); `wanted_test.dart`; `command_test.dart` 160; shared `apps/arr_client/lib/features/wanted/wanted_search.dart` |
| US6-3, FR-024 | Health and disk space, read only | Done | `radarr_module.dart` (`ServarrHealth`); `radarr/test/contract/health_test.dart` |
| US6-4 | One unreachable instance does not stop the rest | N/A | Generic (Home) |
| US6-5, FR-026 | Downloaded today and earlier days; recently added | Done | `overview.dart` `recentlyAdded`, `importedOn` (`history`, `history/since` with `eventType=3`, `includeMovie`); `radarr/test/contract/imports_test.dart` |
| US7-1 to 4 | Download client progress beside queue entries and on the movie | Done (shared) | `DetailSlotName.downloadProgress` placed in `movie_detail.dart`; `movie_detail_test.dart` 360, 381; `apps/arr_client/integration_test/progress_test.dart` (fake Radarr) |
| US10-3, FR-051 | Linked subtitle service shows on the movie | Done (fake only) | `DetailSlotName.subtitles` in `movie_detail.dart`; `apps/arr_client/test/app/slots/subtitles_slot_test.dart`. Real Bazarr was only run with Sonarr (matrix) |
| US12-1 to 5, FR-060 | Notifications for import, failed or needs attention, health | Done (shared, fake only) | Engine in `packages/core/lib/src/background/notification_engine.dart`; Radarr feeds `eventsSince`, queue, health; `docs/user/notifications.md` lists Radarr; `apps/arr_client/integration_test/notifications_test.dart`. Not run against a real Radarr |

### Cross-cutting

| Id | Requirement | Status | Evidence, or what is missing |
|---|---|---|---|
| FR-019 | No server configuration written | Done | The module writes only `movie`, `movie/editor`, `moviefile`, `command`, `release`, `queue`, `blocklist`, `history/failed`, `manualimport`; `radarr/test/contract/allow_list_test.dart`, `radarr/test/allow_list.dart` |
| FR-072, FR-073 | Destructive actions confirmed; writes sent once, an unknown outcome reported | Done | Contract tests "is sent once"; the failure cases of `delete_test.dart` (97, 165) and `edit_test.dart` (228, 303), `command_test.dart` (130) and `release_test.dart` (173) loop over the shared `writeFailures` list in `radarr/test/contract/manage_support.dart:143-153`, which includes `OutcomeUnknown`; `command_test.dart:153`, `release_test.dart:197` and `add_test.dart:459-477` also have their own `OutcomeUnknown` cases |
| edge: time zones | Dates from server timestamps in device time | Done | Calendar `_day` and the detail's `day()` (`movie_detail_sections.dart`) treat a release date as a day, not an instant; history times are instants shown in local time |
| edge: older or newer server | Blocked with explanation or allowed with notice | Done | See US1-8 |
| FR-075, SC-011 | Screen reader, 200% text, 48 dp targets | Partly | 200% fit tests only (`movie_actions_test.dart:666`, `movie_detail_test.dart:596`); no `expectAccessible` over the movie screen ([#237](https://github.com/arr-client/arr-client/issues/237), task T159). The shared screens have it (#204); TalkBack ran once on a movie and the queue (release checks, gate T081) |
| FR-008, constitution V | Supported minimum matched by behaviour, verified by fixtures or a recorded check | Missing | Row Radarr 5.6 is Unverified, evidence "None" (`docs/verification-matrix.md`); task T082 open. Fixtures: 7.0.3.10918 only ([#236](https://github.com/arr-client/arr-client/issues/236)) |
| T082 | A recorded manual check of Radarr on real servers | Missing | Sonarr had seven rounds. Radarr only ran in the pre-release gate (7.0.3, v0.1.0-beta.1: connect over HTTP, a movie's detail, offline data, add a movie, queue, history, mark failed, blocklist, TalkBack on a movie) in `docs/release-checks.md`; no edit, delete, release grab, manual import, calendar, wanted, notification or older version |

## Compared with Sonarr

Each Sonarr feature or fix of the last weeks, and whether Radarr has it, wired.

| Sonarr item | Radarr equivalent | Status | Evidence |
|---|---|---|---|
| Needs attention state (#206, PR #213) | Same states for a movie | Missing | [#235](https://github.com/arr-client/arr-client/issues/235). `sonarr/lib/src/models/queue_effect.dart` has the rule; `radarr/lib/src/adapters/queued_movies.dart` does not |
| Activity history row names the episode (#221, PR #223) | Movies have no episode | N/A | `radarr/lib/src/adapters/activity.dart` accepts `withEpisodes` and ignores it; the row title is the release name, as for Sonarr |
| Server error shows what the server said (#228) | Same | Done (shared) | Core; the module returns the client's failure unchanged (`radarr_api.dart` `_get`, `_delete`; `servarr_client.dart` `_send`) |
| Add page follows a delete elsewhere (#227) | Same | Done (shared); no module test | `AddController` listens to `cache.removals`; Radarr `delete` calls `cache.remove` (`manage.dart`). Sonarr's `delete_test.dart` also pins that the removed ref is the one `find` reports as existing; Radarr's has no such test |
| Leave the screen of an item the user deleted (#198, PR #201) | Same | Done | `movie_actions.dart` `openMovieDeleteFlow`; `movie_actions_test.dart` 485, 504 |
| A message of a pushed page goes when the page is left (#224), item gone | Same | Done (shared) | `StateScaffold`, `ItemGoneView` (`ui`); used by `movie_detail.dart` |
| Queue include parameters (`includeSeries`, `includeEpisode`) | Radarr's queue and history need only the movie id | N/A | `radarr_api.dart` sets `includeUnknownMovieItems`; ids come from `movieId`. `includeMovie` is sent for the history reads that show a title (`overview.dart`) |
| Interactive search lines with absolute numbers (#219) | Movies have none | N/A | `release_record.dart` `_numbering` only reads absolute numbers |
| Accessibility checks (#204) | Same for the movie screen | Missing | [#237](https://github.com/arr-client/arr-client/issues/237); of the module tests, only `sonarr/test/widget/accessibility_test.dart` uses `expectAccessible`; the app tests (`apps/arr_client/test/features/...`, `test/app/slots/...`) use it too, with fake modules |
| History event labels incl. "Download ignored" (#212) | Same | Done | `radarr/test/widget/event_labels_test.dart`, `movieEventLook` |
| Fixtures for older versions (#186) and the older-version fixes it found (#196) | Same, for 5.6 | Missing | [#236](https://github.com/arr-client/arr-client/issues/236) |
| Absolute and daily numbering (#185, #205), all-unmonitored container state (#183), Bazarr text (#226) | Not for movies | N/A | |

## Reading the module for defects

What was checked, and what it found.

| Area | Result |
|---|---|
| State rules | `movieState`: downloading, then downloaded (file, monitored or not), then unmonitored, then unreleased (server's `isAvailable`), then missing, which is the order of `ItemState.resolve` and of the spec. The only defect is the queue input ([#235](https://github.com/arr-client/arr-client/issues/235)) |
| Minimum availability and release dates | The state takes availability from the server (`isAvailable`), not from the dates, so how the minimum availability and the release dates decide it is the server's. Dates are days: both screens use the UTC year, month and day of the written date. An add always sends a minimum availability (`released` when none is chosen), as the lookup's `tba` would count as available at once (`lookup.dart`, `add_test.dart` 238-265) |
| Edit round trip | `ServarrClient.edit` reads the movie, sets only the changed fields, and writes the whole record back to `PUT movie/{id}` (`servarr_manage.dart`); `edit_test.dart` checks every other field stays. No path field, as for Sonarr |
| Delete flags | Both `deleteFiles` and `addImportExclusion` are always sent (`radarr_api.dart` `deleteMovie`); `delete_test.dart` |
| Search commands | Each command names its movies; one with none is refused before it is sent (`manage.dart`, `servarr_manage.dart` `startCommand`) |
| 404 and old versions | A 404 on the status path is WrongService; below 5.6 is UnsupportedVersion; a queue that is 404 is turned into a server error so that it does not say a movie is gone (`queued_movies.dart`, `queue_state_test.dart` 107). What an old Radarr's records lack is unknown without fixtures ([#236](https://github.com/arr-client/arr-client/issues/236)) |
| Cache | A failed queue read leaves the cache as it was (`queue_state_test.dart` 71-116); this also means a failing queue read fails the library, the calendar and the wanted lists (the same for Sonarr, by design) |
| Not defects, noted | The comment in `overview.dart` (line 130) said "by title, descending" while the query asks ascending, which is Radarr's own default order for both wanted lists (sort key `movieMetadata.sortTitle`); the query was right and the comment wrong. This PR corrects the comment only, with no change of behaviour. `movieFolderImported` counts as an import for notifications, as `seriesFolderImported` does for Sonarr |

## Issues filed by this audit

- [#235](https://github.com/arr-client/arr-client/issues/235) Radarr: a movie whose queue entry is finished but cannot be imported reads "Downloading" (wrong data)
- [#236](https://github.com/arr-client/arr-client/issues/236) Radarr: contract fixtures exist for 7.0.3 only, not for the 5.6 minimum (missing feature)
- [#237](https://github.com/arr-client/arr-client/issues/237) Radarr: the movie screen has no widget-level accessibility check (missing feature)

Open issues that touch Radarr without being about it: [#229](https://github.com/arr-client/arr-client/issues/229)
(response bodies without a size limit), [#169](https://github.com/arr-client/arr-client/issues/169) (a library read finishing after the
database closed), [#146](https://github.com/arr-client/arr-client/issues/146) and [#161](https://github.com/arr-client/arr-client/issues/161)
(library back handling). The search `gh issue list --state all --search Radarr` finds no issue about Radarr itself
other than #153 (closed) and #37 (closed, a cover URL).

## What would make Radarr complete

In order: fix #235; record fixtures of Radarr 5.6 and fix what they show (#236); the accessibility check
(#237); then the manual check against real servers on an emulator, 5.6 and the current version, as
Sonarr had (T082), after which the matrix row can change.
