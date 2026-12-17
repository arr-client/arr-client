# Radarr parity: what Radarr does, what the app does, what is left

Status: read of `main` at 29c5768f (2026-12-06), after the merged pull requests #240 to #372, with the rows of #373 to #410 brought up to date on 2026-12-07. It replaces `docs/radarr-gap-audit.md`, which was taken at e73e34e and was stale. Nothing was run on a device: every row was checked by locating the code and the test that covers it. Where a row says Done, the files named were found and the test exists; the tests run against fakes and against recorded Radarr 5.6.0.8846 and 7.0.3.10918 values, not against a phone.

## 1. How this was made

- Source read: `packages/modules/radarr` (adapters, api, models, screens, its contract and widget tests and the fixtures of both versions), `apps/arr_client/lib/features` (library, wanted, activity, calendar, home, status, statistics, server_commands, import_existing, import_lists, discover) and their tests, `docs/decisions/`, `docs/wiki`, `docs/release-checks.md`, `docs/verification-matrix.md`, `git log`, the issues #235 to #372 and the open backlog #354.
- The format and the status words are those of [sonarr-parity.md](sonarr-parity.md): Done (the code on `main` delivers the row), Partial (some of it is on `main`; the Note says what is not), Missing (nothing on `main`), Out of scope (an owner decision or FR-019; the Note cites it).
- "Shared" means code in `apps/arr_client`, `packages/core`, `packages/servarr` or `packages/ui` that the Radarr module feeds; its tests use fake modules, and the Radarr feed is tested in the module.
- Work in progress that is not on `main` is Missing here and says which pull request or builder has it.
- Rule for scope: the app is for using the services (constitution principle I, FR-019). The owner decision of 2026-12-05 (#261, #268) applies: no editing of a path and no moving of files.

## 2. Summary

| Status | Rows |
|---|---|
| Done | 62 |
| Partial | 0 |
| Missing | 0 |
| Out of scope | 4 |
| Total | 66 |

Left, in one place:

- Partial: none. The library read is still one unpaged `GET movie`, now with the core size limit on an answer (#391).
- Open follow-ups of merged work: none of #361, #366, #369, #295, #229 is open. #354 stays open only until its closing (every item is done).

## 3. Feature by feature

### Connection and versions

| Radarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Connect with the API key, name and version | Probe `system/status`, port 7878, key in `X-Api-Key`. | Done | `packages/modules/radarr/lib/radarr_module.dart` (`probe`); `packages/modules/radarr/test/contract/probe_test.dart` | none | |
| Failure classes | Wrong service, rejected key, proxy page, rejected host name, no answer. | Done | `radarr_module.dart` `_classify`; `probe_test.dart` | none | |
| Minimum 5.6, tested 7.0.3.10918 | Older refused, newer allowed with a notice. | Done | `radarr_module.dart` `_minimumVersion`, `_testedVersion`; `probe_test.dart` group version | none | |
| Contract fixtures for both versions | Recorded reads of 5.6.0.8846 and 7.0.3.10918. | Done | `packages/modules/radarr/test/fixtures/versions/5.6.0.8846`, `7.0.3.10918`; `test/contract/versions_test.dart`; #241 | #236 (closed) | Fixtures were added for each later feature (history filters, wanted, calendar, import). |

### Library

| Radarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Poster grid, list and Overview | The three layouts of the series library, per profile, with display options (year, runtime, rating, certification and the three dates). | Done | `apps/arr_client/lib/features/library/library_view_body.dart` (`_rich`), `library_overview_tile.dart`, `library_display_sheet.dart`; `apps/arr_client/test/features/library/library_movie_parity_test.dart`; #365 | #348 (closed) | |
| Movie state on each tile | Downloaded, Missing, Unreleased, Unmonitored, Downloading, Needs attention, from file, monitored, `isAvailable` and the queue rule. | Done | `packages/modules/radarr/lib/src/models/movie_record.dart` `movieState`; `adapters/queued_movies.dart`; `test/contract/queue_state_test.dart`; `QueueEffect` in `packages/core`; #240 | #235 (closed), #366 (closed) | A movie that starts downloading after the fetch shows its download (#400). |
| Live progress on a tile | Share of bytes arrived over the size of the queued releases. | Done | `apps/arr_client/lib/features/library/library_downloads.dart` (`MovieDownloads`); `library_movie_parity_test.dart`; #365 | #348 (closed) | |
| Colour key and summary | Legend and totals (movies, monitored, on disk, missing, downloading, size). | Done | `library_legend_sheet.dart`; `library_movie_parity_test.dart` (colour key tests) | #348 (closed) | |
| Search button on a Missing movie | Offered on Missing only, with the confirmation of a selection search. | Done | `library_tiles.dart`, `library_overview_tile.dart`; `library_movie_parity_test.dart` | #348 (closed) | |
| Sort keys | Title, monitored status, added, year, size, rating, runtime, in cinemas, digital, physical, quality profile, tags, path; empty values last. | Done | `packages/modules/radarr/lib/src/adapters/library_ordering.dart`; `apps/arr_client/test/features/library/library_movie_ordering_test.dart`, `packages/modules/radarr/test/contract/library_ordering_test.dart`; #362 | #349 (closed) | Computed on the phone from the one `GET movie`. |
| Quick filters and facet filters | Monitored, Downloaded, Released, Wanted, Missing; genre, studio, certification, original language, movie status, collection. | Done | `library_quick_filters.dart`, `library_facets.dart`; `apps/arr_client/test/features/library/library_facet_filters_test.dart`; #362 | #349 (closed) | Named saved filters, year and root folder filters are not built. |
| Filter by state, profile, tag; text filter; remembered | Shared library filters. | Done | `library_query.dart`; `library_query_test.dart`, `library_sort_filters_test.dart` | none | Shared. |
| Fast scroll handle | Bubble follows the sort, including the movie keys. | Done | `library_fast_scroll.dart`, `library_fast_scroll_index.dart`; `library_fast_scroll_test.dart` | none | Shared. |
| Header search over alternate titles and ids | The text field finds a title, an alternate title and a TMDb or IMDb id. | Done | `library_toolbar.dart`; #390 | #259, #354 | |
| Update all, RSS sync, Search all missing | Three confirmed buttons with progress; Radarr names are `RefreshMovie`, `RssSync`, `MissingMoviesSearch`. | Done | `apps/arr_client/lib/features/server_commands/`; `packages/modules/radarr/lib/src/adapters/manage.dart` (`LibraryCommands`); `test/contract/library_commands_test.dart`; `apps/arr_client/test/features/server_commands/server_commands_movies_test.dart`; #372 | #354 item 15 | |
| Missing count on the Home tile | A red "N missing" chip with an icon on the tile of this service while any movies are missing, nothing while there are none or it could not be read; one `wanted/missing` read of one row per instance (`LibraryCommands.missingCount`), refreshed by the pull-down. | Done | `apps/arr_client/lib/features/home/dashboard/missing_board_data.dart`; `service_tiles_data.dart`; `service_tiles.dart`; `apps/arr_client/test/features/home/missing_tile_test.dart`; `docs/decisions/2026-12-16-service-tiles-missing-count.md` | #678 | |
| Queue split on the Home tile | The tile counts the queue as downloading (purple, downloading icon), needs attention (red with an error icon when any entry failed or is in error, otherwise orange with a warning icon) and waiting (neutral, clock icon), and says how many were marked as seen; a count of zero is left out and a failed, blocked or stuck entry is not counted as downloading, except an entry with status failed or downloadClientUnavailable and tracked state importing, which `QueueEffect` still counts as downloading. A tap on the attention pill opens Activity with the Warning filter on. The classification is `QueueEffect` through `QueueTally`, the same as the Activity badge and the Warning filter. | Done | `packages/core/lib/src/models/queue_view.dart` (`QueueTally`); `apps/arr_client/lib/features/home/service_tiles_data.dart`; `service_tiles.dart`; `apps/arr_client/test/features/home/queue_tile_test.dart`; `docs/decisions/2026-12-16-service-tile-queue-split.md` | #724 | |
| Select mode: edit monitoring, quality profile, tags | `PUT movie/editor` with `movieIds`. | Done | `manage.dart` `bulkEdit`; `test/contract/edit_test.dart` (bulk); `apps/arr_client/test/features/library/manage_movie_test.dart`; `bulk_edit_sheet.dart` | none | Root folder change is out of scope. |
| Select mode: Monitoring, Rename, Delete as selection actions (`LibraryBulk`) | The movie library offers Edit, Monitoring (monitored or not monitored), Rename files and Delete beside Search; Rename is `RenameMovie`, Delete is `DELETE movie/editor` with the same acknowledgement as a series. Quality profile and tags stay in Edit. No root folder, path or move. | Done | `packages/modules/radarr/lib/src/adapters/manage.dart` (`bulkMonitoring`, `bulkRename`, `bulkDelete`); `packages/modules/radarr/test/contract/bulk_actions_test.dart`; `apps/arr_client/test/features/library/manage_movies_actions_test.dart` | #354 item 17 | Verified on Radarr 5.6.0.8846 and 7.0.3.10918 (decisions.md, 2026-12-07). |
| Library read | One unpaged `GET movie`. | Done | `packages/modules/radarr/lib/src/api/radarr_api.dart` `movies`; `apps/arr_client/integration_test/browse_test.dart` (2,000 and 10,000 movies on a fake server) | #229 (closed) | The core client stops reading an answer over its size limit (#391). |
| Table view and column picker | Not offered on phones. | Out of scope | `docs/decisions/` 2026-12-05 (#258) | none | Columns are sort keys and display options. |

### Movie page

| Radarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Detail: overview, year, runtime, genres, certification, ratings, studio, release dates, cast, crew, profile, path, file, history | Read only sections. | Done | `packages/modules/radarr/lib/src/screens/movie_detail*.dart`; `test/widget/movie_detail_test.dart`; `test/contract/options_credits_test.dart`, `item_history_test.dart` | none | |
| Header facts: status chip, original language, collection name, minimum availability, tags, alternate titles, trailer, Missing line | Only what the server sends; nothing is invented from dates. | Done | `movie_detail_header.dart`, `movie_header_parts.dart`; `test/widget/movie_header_test.dart`; #360 | #350 (closed) | Leftover test gaps: #361. |
| Previous and next movie buttons | Under the actions. | Done | `lib/src/screens/movie_steps.dart`, `movie_detail.dart`; `test/widget/movie_steps_test.dart`, `test/contract/movie_steps_test.dart`; #691 | #691 (open) | Previous movie and Next movie step through the saved library in sort title order (lower case, ties as the library list breaks them), replace the page and ask the server for nothing; they are left out at the ends, for one movie and when no library is saved. |
| External links | TMDb, IMDb, Trakt, trailer (YouTube id checked). | Done | `movie_links.dart`; `movie_header_test.dart` | #350 (closed) | The `website` field is not linked. |
| Monitored switch, search automatically, refresh, rescan | Each names its movie; reverts with the reason on refusal. | Done | `manage.dart`, `movie_actions_controller.dart`; `test/widget/movie_actions_test.dart`, `test/contract/command_test.dart`, `edit_test.dart` | none | |
| Edit quality profile, tags, minimum availability | Whole record read again, only the changed fields sent. | Done | `manage.dart` `edit`; `apps/arr_client/lib/features/library/manage/edit_sheet.dart`; `edit_test.dart` ("keeps every other field", "applies to the movie as the server has it now") | none | No path field. |
| Delete movie | Dialog names folder, file count, size; files and import exclusion off by default. | Done | `radarr_api.dart` `deleteMovie`; `delete_dialog.dart`; `test/contract/delete_test.dart`; `apps/arr_client/test/features/library/manage_movie_test.dart`; #357 | #351 (closed) | |
| Delete the movie file | Confirmation, `DELETE moviefile/{id}`. | Done | `radarr_api.dart` `deleteMovieFile`; `movie_actions.dart`; `delete_test.dart`; `movie_actions_test.dart` | none | |
| Movie file card: media info, languages, custom formats, release group, scene name, change through `PUT moviefile/editor` | The file card shows quality and whether the cutoff is met (icon and words), size, languages, video and audio, audio languages, subtitles, run time, release group, scene name, custom formats and score, date added, file name and path; it leads to the history and can change quality, languages and release group after a confirmation. | Done | `movie_file_card.dart`; `movie_file_edit_page.dart`; `movie_actions.dart` `editMovieFile`; `files.dart` `edit`; `test/contract/file_card_test.dart`; `test/widget/movie_actions_test.dart`; `test/widget/accessibility_test.dart` | none | `PUT moviefile/bulk` is not on 5.6.0.8846 (404), so the one write is `PUT moviefile/editor`, which both pinned versions answer. No path edit (out of scope). |
| Rename preview and run | Preview of what Radarr would rename (`GET rename?movieId=`), then `RenameFiles` for the chosen files. | Done | `packages/modules/radarr/lib/src/adapters/files.dart`, `models/rename_preview.dart`, `screens/rename_page.dart`; `packages/modules/radarr/test/contract/rename_test.dart`, `rename_diff_test.dart`, `test/widget/rename_test.dart`; #375 | #354 item 10 | Renames files only; nothing is moved or edited by path. |
| Interactive search | Title, indexer, size, age, quality, languages, seeders, score, rejections; sort and filter; grab of a rejected release confirms. | Done | `RadarrReleaseAdapter` (`GET release?movieId=`); `test/contract/release_test.dart`; `apps/arr_client/test/features/library/releases` | none | |
| Saved data while the server is down, item deleted elsewhere, same title in two instances | Age shown, actions off; item gone leaves the list. | Done | `adapters/library.dart`; `movie_detail_test.dart`; `movie_actions_test.dart`; `library_test.dart` group cache | none | |
| Collections and extras | A Collections screen (a shortcut on the Radarr page) lists each collection with its poster, how many of its movies the library has, the movies missing and their release status, and whether it is monitored. The monitor switch sends `PUT collection` with `collectionIds` and `monitored` only. **Add N missing movies** (on a monitored collection) asks first, then sends `RefreshCollections` for that collection and reports from a second read how many arrived. A movie of a collection that the library has opens its movie page on tap (one `GET movie` read matched on `tmdbId`, nothing written). A movie page lists its extra files (`GET extrafile?movieId=`, read only). | Done | `packages/modules/radarr/lib/src/adapters/collections.dart`, `adapters/files.dart` (`extraFiles`), `models/collection_record.dart`, `screens/collections_screen.dart`, `screens/movie_extras.dart`; `packages/modules/radarr/test/contract/collections_test.dart`, `allow_list_test.dart`; `test/widget/collections_test.dart`, `movie_extras_test.dart`; `apps/arr_client/test/features/home/movie_dashboard_test.dart` | #354 item 18, #654 | Recorded on Radarr 5.6.0.8846 and 7.0.3.10918 (decisions 2026-12-07). Not built: a collection tag, root folder or quality profile edit (out of scope), the kind of an extra file (the servers report a `.txt` file as `subtitle`, so it is not shown), delete of an extra file. |
| Collection strip on a movie page | A movie that belongs to a collection shows a Collection section: the collection name, a horizontal strip of its movies (poster, title, year, a state chip with icon and word: the movie state of a library movie from the saved library, Missing, Unreleased or On the exclusion list), the movie of the page marked **This movie**, and **Open collection**. A movie of the library opens its page; one it lacks says **Not in your library** and does not open. One `GET collection` read matched on the TMDb id of the collection; a failed read shows its reason and **Retry** and leaves the page; saved data shows its age. Artwork off shows a placeholder and asks for no picture. Nothing is written. | Done | `packages/modules/radarr/lib/src/screens/movie_collection.dart`, `movie_collection_controller.dart`, `models/collection_record.dart` (`images`); `packages/modules/radarr/test/contract/movie_collection_test.dart`; `test/widget/movie_collection_test.dart` | #689 | Recorded on Radarr 5.6.0.8846 and 7.0.3.10918; no new fixture and no allow-list entry (decisions 2026-12-16). The strip shows its first 40 movies, keeps the movie of the page in the strip when it sits past the 40th, and says how many more there are. A saved library older than a day leaves the states of its movies out (they read In your library) and says so; no new read (#698). |
| Cast and crew photos | Each cast and crew row on the movie page shows a round 40 dp photo from the headshot Radarr already sends (`credit` `images`), a person icon where there is none or it fails, through the shared artwork poster of the instance (artwork off: icon and no picture request). The rows are separate list items, so photos load as the page scrolls. The text and the Show all buttons are unchanged and a screen reader reads name and character or job only. No new read. | Done | `packages/modules/radarr/lib/src/screens/movie_detail_sections.dart` (`movieCreditChildren`), `movie_detail.dart`; `packages/ui/lib/src/widgets/artwork_poster.dart` (headshot, `icon`); `packages/modules/radarr/test/widget/movie_credit_photos_test.dart`; `packages/ui/test/widgets/artwork_poster_test.dart` | #690 | Recorded `credit_1.json` of 5.6.0.8846 and 7.0.3.10918; no fixture and no allow-list change (decisions 2026-12-16). |
| Subtitles slot and download progress slot | Shared slots on the movie page. | Done | `movie_detail.dart` (`DetailSlotName.subtitles`, `downloadProgress`); `apps/arr_client/test/app/slots/subtitles_slot_test.dart`; `movie_detail_test.dart` | none | Bazarr was run against real servers with Sonarr and 5.6 only. |
| Accessibility of the movie screen | `expectAccessibleThroughout` in light, dark and true black, at 320 dp 200% text and 412 dp, over the screen, menu, no file, offline, failure and long titles. | Done | `packages/modules/radarr/test/widget/accessibility_test.dart`; #239 | #237 (closed) | |

### Add and discover

| Radarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Lookup by title and TMDb id | Results with in-library items marked. | Done | `packages/modules/radarr/lib/src/adapters/lookup.dart`; `test/contract/lookup_test.dart`; `apps/arr_client/integration_test/search_add_test.dart` | none | |
| Add with root folder, profile, monitor option, tags, search now, minimum availability | Last choices preselected; always sends a minimum availability. | Done | `lookup.dart` `addOptions`, `add`; `test/contract/add_test.dart`; `apps/arr_client/lib/features/search/add/add_form.dart` | none | |
| Added elsewhere meanwhile | Says so and offers to open. | Done | `lookup.dart`; `add_test.dart` | none | |
| Richer lookup tile facts | A movie result shows year, studio, runtime, certification, genres, release status chip (To be announced, Announced, In cinemas, Released: icon, word and colour from the shared state tokens), one rating with its site, and where it is already in the library. A field the server omits or sends as zero is left out. | Done | `packages/modules/radarr/lib/src/models/movie_record.dart` (`readCandidate`); `packages/core/lib/src/models/candidate_facts.dart`; `apps/arr_client/lib/features/search/search_facts.dart`; `packages/modules/radarr/test/contract/lookup_test.dart`, `versions_test.dart`; `apps/arr_client/test/features/search/search_screen_test.dart` | #354 item 19 | Read from the lookup answer of both versions; nothing is asked of the server that the lookup did not already return. |
| Import existing movies | Unmapped folders of a root folder, each looked up by name, matched and added where it is. | Done | `packages/modules/radarr/lib/src/adapters/lookup.dart` (`RadarrLookupAdapter implements ExistingImport`); `packages/modules/radarr/test/contract/import_existing_test.dart`; `apps/arr_client/lib/features/import_existing/`; `apps/arr_client/test/features/import_existing/import_movies_test.dart`; #371 | #354 item 9 | Never types or edits the path and moves nothing. |
| Import lists (read only) | The import lists the server holds, read from `GET importlist` with the quality profile named; no write. | Done | `packages/modules/radarr/lib/src/adapters/lookup.dart` (`ImportLists`); `apps/arr_client/lib/features/import_lists/import_lists_screen.dart`; `packages/modules/radarr/test/contract/import_lists_test.dart`; `apps/arr_client/test/features/import_lists/movie_import_lists_test.dart`; #376 | #354 item 16 | |
| Discover movies (Seerr shelves) | Seerr shelves for movies (trending, upcoming, recommendations), with Request and Add; offered when the profile has a Seerr. | Done | `apps/arr_client/lib/features/discover/discover_page.dart`, `discover_data.dart`; `packages/core/lib/src/discovery/provider_discovery_source.dart`; `apps/arr_client/test/features/discover/discover_movies_test.dart`; `packages/core/test/discovery/discovery_test.dart`; #374 | #354 item 14 | |
| Add import lists, exclusions, root folders | Server configuration. | Out of scope | FR-019 | none | |

### Activity

| Radarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Queue with progress, time left, quality, client, state | Combined queue; each entry names the movie with its poster, and the details give indexer, languages and score (#405). | Done | `packages/modules/radarr/lib/src/adapters/activity.dart`; `test/contract/queue_test.dart`, `activity_test.dart`; `apps/arr_client/test/features/activity/queue` | none | |
| Needs attention | One rule: import blocked, failed, stalled or erroring client, import pending with a warning. | Done | `QueueEffect` in `packages/core`; `queue_state_test.dart`; #240, #342, #356 | #235 (closed), #336, #344 | |
| Remove (client copy, blocklist, skip redownload), several, grab now | Confirmed, sent once. | Done | `activity.dart` `remove`, `removeMany`, `grabNow`; `activity_test.dart` | none | |
| Manual import | Matches, rejections, corrections; warning about what an import may delete. | Done | `activity.dart` `importCandidates`, `reprocess`, `importFiles`; `test/contract/imports_test.dart`, `import_mapping_test.dart`; `apps/arr_client/test/features/activity/manual_import` | #153 (closed) | |
| History overall and per movie; mark as failed | Newest first, movie names in rows and in the detail sheet. | Done | `activity.dart` `RadarrHistoryAdapter`; `activity_test.dart`, `item_history_test.dart`; `apps/arr_client/test/features/activity/history/history_movies_test.dart` | none | |
| History and blocklist filters | Event kind, quality, language asked of the server with Radarr's event numbers; protocol on the blocklist. | Done | `adapters/activity.dart`; `test/contract/history_filter_test.dart`; `history_movies_test.dart`; #367 | #354 item 13 | No date range: neither endpoint takes a date (decisions 2026-12-06). |
| Blocklist, remove one or several | Shared. | Done | `activity.dart` `blocklist`, `unblock`; `activity_test.dart` | none | |

### Wanted, calendar, dashboard

| Radarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Wanted: missing and cutoff unmet; search one, several, all | With the count and the confirmation. | Done | `packages/modules/radarr/lib/src/adapters/overview.dart` `RadarrWantedAdapter`; `test/contract/wanted_test.dart`; `apps/arr_client/test/features/wanted/wanted_movies_test.dart` | none | |
| Wanted sort keys, monitored filter, last searched, Monitor selected | Added only on 5.x, last searched only from 7.x. | Done | `RadarrWantedAdapter` (`WantedControls`); `test/contract/wanted_controls_test.dart`; `apps/arr_client/test/features/wanted/wanted_controls_test.dart`; #368 | #354 item 12 | Notes: #369. |
| Calendar of releases | One event per in cinemas, digital, physical date, in device time. | Done | `overview.dart` calendar adapter; `test/contract/calendar_test.dart`; `apps/arr_client/test/features/calendar/calendar_status_test.dart` | none | |
| Calendar options: Show unmonitored, tag filter | Sent to the server and applied on the phone. | Done | `overview.dart`; `calendar_test.dart`; `calendar_status_test.dart` (movies); #357 | #347 (closed) | |
| Service page dashboard | Needs attention, upcoming releases, downloading now, recently added, this week, your movies. | Done | `apps/arr_client/lib/features/home/dashboard/movie_dashboard.dart`; `apps/arr_client/test/features/home/movie_dashboard_test.dart`, `movie_logic_test.dart`; #370 | #353 (closed) | |
| Downloaded today and recently added on Home | History since, `eventType=3`. | Done | `overview.dart` `recentlyAdded`, `importedOn`; `test/contract/imports_test.dart` | none | |

### System and statistics

| Radarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Health and disk space | Read only, on Home and the service page. | Done | `radarr_module.dart` (`ServarrHealth`); `test/contract/health_test.dart` | none | #242 (closed): Radarr 7.0.3 sent a key as the text of one check. |
| Status, scheduled tasks, updates, events | Read only; no Test, Restart, Update or Backup. | Done | `packages/modules/radarr/lib/src/adapters/system.dart`; `test/contract/system_test.dart`; `apps/arr_client/lib/features/status/`; `apps/arr_client/test/features/status`, `features/home/movie_system_entry_test.dart`; #363 | #352 (closed) | |
| Statistics | Totals and charts computed from the library read; Show as table. | Done | `apps/arr_client/lib/features/statistics/movie_statistics_screen.dart`, `movie_statistics_logic.dart`; `apps/arr_client/test/features/statistics/movie_statistics_*_test.dart`; #372 | #354 item 8 | Size by root folder is not drawn. |
| Notifications: imported, needs attention, health | Shared engine fed by Radarr. | Done | `packages/core/lib/src/background/notification_engine.dart`; `apps/arr_client/integration_test/notifications_test.dart` | none | Fake only until the real-server rounds. |
| Writes limited to the allow-list | No server configuration written. | Done | `packages/modules/radarr/test/allow_list.dart`, `test/contract/allow_list_test.dart` | none | FR-019. |

### Out of scope

| Radarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Edit the path of a movie, move files, change the root folder | Never offered; the path is shown and sorted only. | Out of scope | `docs/decisions/` 2026-12-05 (#261, #268), 2026-12-06 (#349) | none | Owner decision. |
| Settings pages, custom formats, profiles, indexers, clients | Server configuration. | Out of scope | FR-019 | none | |

## 4. Open issues

- #354 the backlog: items 8 to 19 are done (#372, #371, #375, #368, #367, #374, #376, #394, #395, the lookup facts of item 19 and the collections and extra files of item 18); every item is done. #262 (server commands from the library toolbar and the calendar) is in (#386).

## 5. Verification: what is not verified

Radarr is partly verified: round 1 on real servers (5.6.0.8846 and 7.0.3.10918, an emulator, 2026-12-04) and round 2 (2026-12-07, the adapters without a device) are recorded in [release-checks.md](../release-checks.md#radarr-against-real-servers), and it ran before every screen in section 3 that is newer than #240. The history and blocklist filters, Wanted controls and the calendar options were checked against throwaway containers of both versions by their authors (decisions.md). Nothing in the newer screens (dashboard, status, statistics, commands, Overview, ordering, import) was run on a release build, on a phone or with TalkBack: the device list is the Radarr section of the release checks, all boxes unchecked.
