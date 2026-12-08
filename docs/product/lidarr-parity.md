# Lidarr parity: what Lidarr does, what the app does, what is left

Status: product owner reading of `main` at b1d053f7 (2026-12-07), after the merged pull requests up to #410. Nothing was run, on a device or against a server: every row was checked by locating the code, and the test that covers it where there is one. Where a row says Done, the files named were found; the tests run against fakes and against recorded Lidarr 3.1.6.5079 and 2.0.7.3849 values (the two versions in `packages/modules/lidarr/test/fixtures`), not against a phone and not against a real server.

## 1. How this was made

- Source read: `packages/modules/lidarr` (adapters, api, models, screens, contract and widget tests, fixtures), `packages/core/lib/src/module/capabilities` (the interfaces Sonarr and Radarr implement and Lidarr does not), `packages/servarr`, `apps/arr_client/lib/features` (library, wanted, activity, calendar, home, search, statistics, status, server_commands, import_existing, import_lists, discover), `docs/decisions/`, `docs/wiki/Music-and-books.md`, `docs/verification-matrix.md`, the issues (`gh issue list --state all`), and the Lidarr web UI as known from its API and frontend (`Artist/Index`, `Artist/Details`, `Album/Details`, `TrackFile`, `Wanted`, `Activity`, `Calendar`, `AddNewArtist`, `System`).
- The format and the status words are those of [radarr-parity.md](radarr-parity.md) and [sonarr-parity.md](sonarr-parity.md): Done (the code on `main` delivers the row), Partial (some of it is on `main`; the Note says what is not), Missing (nothing on `main`), Out of scope (an owner decision or FR-019; the Note cites it).
- "Shared" means code in `apps/arr_client`, `packages/core`, `packages/servarr` or `packages/ui` that the Lidarr module feeds; its tests use fake modules.
- Rule for scope: the app is for using the services (constitution principle I, FR-019). The owner decision of 2026-12-05 (#261, #268) applies: no editing of a path and no moving of files; a server-side rename with a preview and a confirmation is allowed. No iCal address. Importing an existing library is in scope.
- Every Missing and Partial row names the issue that carries it (#411 to #422, opened with this document).

## 2. Summary

| Status | Rows |
|---|---|
| Done | 62 |
| Partial | 2 |
| Missing | 4 |
| Out of scope | 8 |
| Total | 76 |

Left, in one place:

- P1, blockers for a Lidarr release: #411 (an unreleased album reads Missing, a stuck download reads Downloading), #412 (queue, history, blocklist, calendar and Home do not name the album or show its cover), #414 (Lidarr is not verified on a real server; no release notes, no device checklist, a stale wiki page).
- P2: #418 (rename and retag), #420 (statistics: albums by type; the service page dashboard is done), #422 (import existing artists; import lists are P3 inside it).
- Already fine and not to be redone: manual import for music (deletion warning, album, release and track pickers, #110 and #136 closed), interactive search, add of an artist and of an album of a new artist, edit and delete of an artist, delete of a track file, offline cache, calendar of releases, Wanted lists.

## 3. Feature by feature

### Connection and versions

| Lidarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Connect with the API key, name and version | Probe `api/v1/system/status`, port 8686, key in `X-Api-Key`. | Done | `packages/modules/lidarr/lib/lidarr_module.dart` (`probe`); `packages/modules/lidarr/test/contract/probe_test.dart` | none | |
| Failure classes | Wrong service, rejected key, proxy page, rejected host name, no answer. | Done | `lidarr_module.dart` `_classify`, `_readStatus`; `probe_test.dart` | none | |
| Minimum 2.0, tested 3.1.6.5079 | Older refused, newer allowed with a notice. | Done | `lidarr_module.dart` `_descriptor`, `_compareVersions`; `probe_test.dart` group version | none | A Lidarr 2.0.7.3849 answers every read and write of the module as the adapter expects (`versions_test.dart`, over its recordings); 2.0.0 to 2.0.6 and the 2.x line up to 3.1.6 were not run. |
| Contract fixtures for each version | Recorded sets of 3.1.6.5079 and of 2.0.7.3849; the 2.0.7 set is read by `versions_test.dart` (every read, and every write against the closed allow-list). | Done | `packages/modules/lidarr/test/fixtures/3.1.6.5079`; `packages/modules/lidarr/test/fixtures/2.0.7.3849`; `packages/modules/lidarr/test/contract/versions_test.dart` | none | The differences seen are in the release checks; no reader needed a change. Versions between and below were not recorded. |
| Real-server rounds, release notes, wiki, device checklist | None. The verification matrix says Unverified; no Lidarr section in the release checks; the Music wiki page says it is not in v0.1.0-beta.1. | Missing | `docs/verification-matrix.md` line 39; `docs/release-checks.md` (no Lidarr section); `docs/wiki/Music-and-books.md` | #414 | |

### Library

| Lidarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Artist index: poster grid, list, overview | A Music tab with the three layouts of the shared library, per profile; artist artwork (poster, banner, fanart) loaded through the instance. | Done | `apps/arr_client/lib/app/navigation/destinations.dart` (`LibraryTab.music`); `packages/modules/lidarr/lib/src/models/media_record.dart` `readImages`; `apps/arr_client/lib/features/library/library_view_body.dart`; `packages/modules/lidarr/test/contract/library_test.dart` group artists | none | Shared layouts; the tiles show only state and size (see below). |
| Artist state on each tile | Missing, Unmonitored, Downloading, Downloaded, Partly downloaded, from `statistics.trackCount` and `trackFileCount`, monitored and the queue. | Partial | `packages/modules/lidarr/lib/src/models/library_record.dart` `containerState`; `adapters/library.dart`; `test/contract/library_test.dart` | #411 | The album's release date is never read, so an unreleased album can read Missing; any queue entry reads Downloading, never Needs attention. |
| Tile facts and progress: albums, tracks on disk of tracks, Continuing or Ended, progress bar | Grid, list and Overview show the status (icon and word), a progress bar in the state colour with the tracks on disk of the tracks wanted, and in the Overview the number of albums; each is switched on or off in Display options. | Done | `packages/modules/lidarr/lib/src/models/library_record.dart` `readArtist`; `apps/arr_client/lib/features/library/library_details.dart` `progressOf`; `library_tiles.dart` `tileStatusWord`; `apps/arr_client/test/features/library/library_artist_test.dart` | none | |
| Sort keys of the artist index | Name, monitored status, quality profile, metadata profile, last album, next album, added, albums, tracks, track progress, size on disk, path, tags; an empty value sorts last. | Done | `packages/modules/lidarr/lib/src/adapters/library_ordering.dart`; `packages/modules/lidarr/test/contract/library_ordering_test.dart`; `library_artist_test.dart` | none | `LidarrLibraryAdapter` is a `LibraryOrdering` as Sonarr and Radarr are. |
| Quick and facet filters | Quick: monitored, unmonitored, missing tracks, continuing, ended. Facets: artist type, genre, metadata profile; quality profile and tags are the filters every library has; remembered and saved with the other filters. | Done | `library_ordering.dart` `lidarrMatches`, `lidarrFacet`; `apps/arr_client/lib/features/library/library_facets.dart`; `library_artist_test.dart` | none | A metadata profile facet holds the profile id and is named from the options of the shown servers. |
| Fast scroll handle, saved filters | Shared. | Done | `library_fast_scroll.dart`, `saved_filters_data.dart` | none | Shared. |
| Update library, RSS sync, Search all missing | `LidarrCommandAdapter` is `LibraryCommands`: `RefreshArtist`, `RssSync` and `MissingAlbumSearch` (monitored), each confirmed in music words, with the missing album count, progress, and a command already running shown as running. | Done | `adapters/manage.dart` `startLibraryCommand`; `test/contract/library_commands_test.dart`; `apps/arr_client/lib/features/server_commands/server_commands_page.dart`; `apps/arr_client/test/features/server_commands/server_commands_music_test.dart` | none | |
| Select mode: edit quality profile, metadata profile, tags | `PUT artist/editor` with `artistIds`. | Done | `adapters/manage.dart` `bulkEdit`; `test/contract/edit_test.dart` group several artists; `apps/arr_client/lib/features/library/manage/bulk_edit_sheet.dart` | none | No root folder change (out of scope). |
| Select mode: Monitoring, Rename, Delete on artists | `LidarrLibraryAdapter` is `LibraryBulk`: Monitoring with the Lidarr monitor options (`POST albumstudio` for the selection), Rename files (`RenameArtist`, after a confirmation) and Delete (`DELETE artist/editor`, files and import list exclusion off by default, titles, files and size named). | Done | `adapters/manage.dart` `bulkMonitoring`, `bulkRename`, `bulkDelete`; `test/contract/bulk_actions_test.dart`; `apps/arr_client/test/features/library/manage_artists_actions_test.dart` | none | Rename has no preview: that is #418. |
| Search button on a Missing artist, search a selection | The confirmed selection search (`ArtistSearch` for one artist, `AlbumSearch` for albums). | Done | `adapters/manage.dart` `LidarrCommandAdapter.search`; `test/contract/command_test.dart` | none | One artist at a time; several artists are refused by the adapter. |
| Library read and offline copy | One unpaged `GET artist` and the queue; the list is kept for offline use with its age; an artist deleted elsewhere leaves the list. | Done | `adapters/library.dart` `list`, `cachedList`; `test/contract/library_test.dart` group cache; `test/widget/artist_screens_test.dart` | none | Not tried at 2,000 artists (`apps/arr_client/integration_test/browse_test.dart` uses movies and series). |
| Table view and column picker | Not offered on phones. | Out of scope | `docs/decisions/` 2026-12-05 (#258) | none | |

### Artist page

| Lidarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Artist detail: banner, cover, overview, state, size on disk, quality profile, metadata profile, tags, path | Read only sections. | Done | `packages/modules/lidarr/lib/src/screens/artist_detail.dart`; `test/widget/artist_screens_test.dart` | none | |
| Albums of the artist, grouped by type, newest first | Albums, EPs, Singles, Broadcasts, Other; each row with cover, secondary types (Live, Compilation, Remix and the others the server sends), release date, tracks on disk of tracks wanted, and the state in a word, an icon and its colour. | Done | `packages/modules/lidarr/lib/src/screens/album_row.dart`; `artist_detail.dart` `_albums`; `screens/labels.dart`; `packages/modules/lidarr/test/widget/artist_page_test.dart`; `test/contract/artist_facts_test.dart` (recorded `album_secondary_types.json`) | none | |
| Per-album monitor switch, search button, tracks on disk of tracks, release date on the artist page | Each row has a switch (`PUT album/monitor`, busy before the answer, read again when the outcome is unknown) and a search button that asks first and then sends `AlbumSearch` for that album. | Done | `album_row.dart`, `album_row_controller.dart`; `artist_page_test.dart` groups the switch of a row, the search button of a row | none | |
| Header facts: status, type, genres, links (MusicBrainz and others), next and last album, rating | Type, status, genres, rating, next and last album in the facts; a button for each link the server sends (a web address only); a value the server omits is left out. | Done | `artist_detail.dart` `_facts`; `artist_links.dart`; `library_record.dart` `readArtist`; `artist_page_test.dart`; `artist_facts_test.dart` | none | |
| Monitored switch, search automatically, refresh metadata, rescan files | Each reverts with the reason on refusal; commands followed to their outcome. | Done | `screens/lidarr_actions.dart`, `lidarr_actions_controller.dart`; `adapters/manage.dart`; `test/widget/artist_actions_test.dart`; `test/contract/command_test.dart`, `monitor_test.dart` | none | |
| Monitor option of an artist (All, Future, Missing, Existing, First, Latest, None) | `POST albumstudio` after a confirmation in the edit sheet. | Done | `adapters/manage.dart` `applyMonitorOption`; `adapters/monitor_options.dart`; `apps/arr_client/lib/features/library/manage/edit_sheet.dart`; `test/contract/monitor_test.dart` group monitoring option | none | |
| Edit quality profile, metadata profile, tags | Whole record read again, only the changed fields sent. | Done | `adapters/manage.dart` `edit`; `edit_sheet.dart`; `test/contract/edit_test.dart` group an artist | none | No path field. |
| Edit: monitor new albums | All new albums, No new albums or Only newer albums (`monitorNewItems` `all`, `none`, `new`); the whole record is read again and only the changed fields sent. | Done | `adapters/manage.dart` `edit`; `edit_sheet.dart`; `test/contract/edit_test.dart`; `apps/arr_client/test/features/library/manage_artist_test.dart` | none | |
| Delete artist | Dialog names folder, file count, size; files and import list exclusion off by default. | Done | `adapters/manage.dart` `delete`; `lidarr_api.dart` `delete`; `apps/arr_client/lib/features/library/manage/delete_dialog.dart`; `test/contract/delete_test.dart` | none | |
| Artist history | History of the artist on the page, and all of it from Show all. | Done | `adapters/activity.dart` `LidarrHistoryAdapter.history`; `test/contract/history_test.dart` | none | |
| Interactive search for an artist | Release list with grab; a rejected release asks first. | Done | `adapters/manage.dart` `LidarrReleaseAdapter`; `test/contract/release_test.dart`; `apps/arr_client/lib/features/library/releases` | none | |
| Edit the path of an artist, move files, change the root folder | Never offered; the path is shown only. | Out of scope | `docs/decisions/` 2026-12-05 (#261, #268) | none | Owner decision. |

### Album page and tracks

| Lidarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Album detail: cover, artist link, type, release date, state, size, overview | Read only sections. | Done | `packages/modules/lidarr/lib/src/screens/album_detail.dart`; `test/widget/artist_screens_test.dart` | none | |
| Album facts: genres, rating, total length, tracks on disk of tracks, links, secondary types, disambiguation | Shown under Details, with the edition in use and a button for each link; a value the server omits is left out. | Done | `screens/album_detail.dart` `_facts`; `library_record.dart` `readAlbum`; `test/contract/album_page_test.dart`; `test/widget/album_page_test.dart` | none | |
| Monitored switch, search automatically, interactive search, refresh, delete album | `PUT album/monitor`, `AlbumSearch`, `RefreshAlbum`, `DELETE album/{id}`. | Done | `adapters/manage.dart`; `test/contract/monitor_test.dart`, `command_test.dart`, `delete_test.dart`; `test/widget/artist_actions_test.dart` | none | |
| Choose the edition (release) of an album | Chosen from the editions the server lists, after a confirmation that says the files are re-matched; the album is read again first; one `PUT album/{id}`. | Done | `screens/edition_page.dart`, `album_changes.dart`; `adapters/album_editor.dart` `setEdition`; `test/contract/album_page_test.dart`, `versions_test.dart`; `test/widget/album_page_test.dart` | none | Behaviour of Lidarr 3.1.6.5079 seen on a throwaway server is in `docs/decisions/` 2026-12-07 (#416). |
| Track list by disc with number, title, length, state | Tracks with a file read Downloaded, without a file Missing or Downloading, by the album's date and queue. | Done | `album_detail.dart` `_tracks`, `_TrackRow`; `adapters/library.dart` `_tracks`; `test/contract/library_test.dart` group tracks | none | |
| Track file: quality, cutoff, codec, bit rate, sample rate, bit depth, channels, size, date added, release group, scene name, path | A card per track file; the cutoff as an icon and words; what the server does not send is left out. | Done | `screens/track_file_card.dart`; `models/media_record.dart` `readFile`; `test/contract/album_page_test.dart`; `test/widget/album_page_test.dart` | none | Release group and scene name were not seen on a real server (they come from a download import). |
| Change the quality of a track file | From the file card, after a confirmation naming the file; the file record is read again first; one `PUT trackfile/editor`. | Done | `screens/quality_page.dart`, `album_changes.dart`; `adapters/album_editor.dart` `setQuality`; `test/contract/album_page_test.dart`, `versions_test.dart` | none | |
| Delete a track file | Confirmation naming the file; re-checks the list first. | Done | `screens/lidarr_actions.dart` `deleteTrackFile`; `lidarr_api.dart` `deleteTrackFile`; `test/contract/delete_test.dart`; `artist_screens_test.dart` | #136 (closed) | |
| Album history | Paged history of the album. | Done | `lidarr_api.dart` `albumHistory`; `history_test.dart` | none | |
| Preview rename and retag, run them | Not offered. | Missing | `adapters/manage.dart`; `screens/lidarr_actions.dart:223-304` | #418 | |
| Saved data while the server is down, item deleted elsewhere | Age shown, actions off; an item that is gone leaves the screen. | Done | `screens/cached_item_controller.dart`; `artist_screens_test.dart` ("what was saved stays", "an artist found gone"); `test/contract/library_test.dart` | none | |
| Accessibility of the screens | The artist page with its album rows, the edit sheet and the artist library (grid, list, overview) at 320 dp and 200% text, in light, dark and true black. | Done | `test/widget/artist_screens_test.dart`; `test/widget/artist_page_test.dart` group the page at 320 dp and twice the text size; `apps/arr_client/test/features/library/manage_artist_test.dart`, `library_artist_test.dart` (`expectAccessibleThroughout`) | none | |

### Add and discover

| Lidarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Lookup of artists and albums by name and by `lidarr:` MusicBrainz id | Both lookups at once; results with in-library items marked. | Done | `packages/modules/lidarr/lib/src/adapters/lookup.dart`; `test/contract/lookup_test.dart`; `apps/arr_client/test/features/search/search_screen_test.dart` | none | |
| Lookup tile facts: disambiguation, type, status, genres, rating, track count | An artist tile shows its type, disambiguation, genres, status and rating; an album tile shows its artist, year, type with secondary types, track count of the monitored release, genres and rating; read aloud as one sentence; a value the server omits or sends as 0 is left out. | Done | `lookup.dart` `_facts`; `apps/arr_client/lib/features/search/search_facts.dart`; `test/contract/lookup_test.dart`; `search_screen_test.dart` | none | The lookup carries no album count for an artist (no `statistics`), so none is shown. docs/decisions/2026-12-07-lidarr-lookup-tile-facts.md. |
| Add artist: root folder, quality profile, metadata profile, monitor option, tags, search for missing albums | Last choices preselected; the search choice is off by default. | Done | `lookup.dart` `addOptions`, `_newArtist`; `test/contract/add_test.dart`; `apps/arr_client/lib/features/search/add/add_form.dart`; `apps/arr_client/test/features/search/add_test.dart` | none | decisions 2026-12-01 (immediate search). |
| Add: monitor new albums | The add form offers all, none and new and sends `monitorNewItems` with the artist. | Done | `lookup.dart` `_newArtist`, `monitor_options.dart`; `add_form.dart`; `test/contract/add_test.dart`; `apps/arr_client/test/features/search/add_test.dart` | none | |
| Add an album of a new artist | Adds the artist with the chosen monitor option and `albumsToMonitor` holding the album, so the album stays monitored after Lidarr refreshes the artist; the sheet says the search starts after the scan. | Done | `lookup.dart` `_addAlbum`; `add_test.dart` group an album; `docs/decisions/2026-11-26-adding-an-album-of-a-new-artist.md`; `docs/decisions/2026-12-07-lidarr-new-artist-album-stays-monitored.md` | none | |
| Added elsewhere meanwhile | Says so and offers to open. | Done | `lookup.dart` `_add`; `lidarr_api.dart` `_refusedBy`; `add_test.dart` group failures | none | |
| Import existing artists (Library Import) | Not offered: no `ExistingImport`; `unmappedFolders` is not read. | Missing | `lookup.dart:11`; `lidarr_api.dart:86` | #422 | Owner: import existing library is in scope. |
| Import lists (read only) | Not offered: no `ImportLists`. | Missing | `lookup.dart:11` | #422 | P3 inside the issue. |
| Discover music | Not offered. | Out of scope | `apps/arr_client/lib/features/discover/discover_page.dart` | none | The discovery source is Seerr, which has no music catalogue; Lidarr has no discovery of its own. Revisit if a source appears. |
| Add import lists, exclusions, root folders, metadata profiles | Server configuration. | Out of scope | FR-019 | none | |

### Activity

| Lidarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Queue with progress, time left, quality, client, state | Combined queue, unmatched downloads included (`includeUnknownArtistItems`). | Done | `packages/modules/lidarr/lib/src/adapters/activity.dart` `LidarrQueueAdapter`; `lidarr_api.dart` `queue`; `test/contract/queue_test.dart` | none | |
| Queue entries name the artist and album with the cover | A row and its details show "Artist - Album" with the square album cover, the release name beneath, the indexer and the score; an entry no artist matches keeps the release name. | Done | `lidarr_api.dart` `queue`; `models/queue_record.dart`; `apps/arr_client/lib/features/activity/queue/queue_tab.dart`; `test/contract/queue_test.dart`; `apps/arr_client/test/features/activity/queue/queue_test.dart` | none | Lidarr sends no languages on a queue record. |
| Needs attention (the one rule, filter, badge) | The shared `QueueEffect` rule on the queue tab. | Done | `packages/core` `QueueEffect`; `apps/arr_client/lib/features/activity/queue`; `test/contract/queue_test.dart` ("a download that could not be imported awaits help") | #336, #344 | The library, Wanted and calendar do not use it for Lidarr (#411). |
| Remove (client copy, blocklist, skip redownload), several, grab now | Confirmed, sent once. | Done | `activity.dart` `remove`, `removeMany`, `grabNow`; `queue_test.dart` group actions | none | |
| Manual import from a queue entry | Matches, rejections; album, release and track pickers cleared when the artist changes; reprocess after choosing an album; warning that each chosen track's file, lyrics and extra files are deleted, and that files not chosen may go with the download; files matched to different releases of one album refused. | Done | `activity.dart` `importCandidates`, `importRelease`, `canImport`, `reprocess`, `importFiles`; `test/contract/manual_import_test.dart`; `apps/arr_client/test/features/activity/manual_import/music_books_test.dart`; `docs/wiki/Music-and-books.md` | #110, #136 (closed) | Not run on a real server (#414). |
| Manual import of any folder | Not offered: it needs a typed path. | Out of scope | `docs/decisions/` 2026-12-05 (#261, #268) | none | |
| History overall and per artist and album; mark as failed | Newest first, event icons and words. | Done | `activity.dart` `LidarrHistoryAdapter`; `test/contract/history_test.dart`, `test/widget/event_labels_test.dart`; `apps/arr_client/test/features/activity/history/history_tab_test.dart` | none | |
| History and Blocklist name the artist and album | A history row and its sheet read "Album: Artist - Album"; a blocklist row names the artist. | Done | `packages/servarr/lib/src/records/history_record.dart` `embeddedSubject`; `activity/blocklist_record.dart`; `test/contract/history_test.dart`; `apps/arr_client/test/features/activity/history/history_albums_test.dart` | none | The server sends no album title with a blocklist record, so it names the artist only. |
| History and Blocklist filters: event kind, quality, protocol | History filters by Grabbed, Imported, Download failed, File deleted, File renamed, File retagged and Download ignored (event numbers 1, 3, 4, 5, 6, 9, 10, read back from a throwaway 3.1.6.5079 server) and by quality; the Blocklist by protocol. | Done | `packages/modules/lidarr/lib/src/adapters/activity.dart` `LidarrHistoryAdapter` (`HistoryControls`); `lidarr_api.dart` `eventTypeIds`; `test/contract/history_controls_test.dart`; `apps/arr_client/test/features/activity/history/history_album_filters_test.dart` | none | No artist choice and no date range (the server takes none); Lidarr's blocklist ignores every filter, so the protocol is kept on the device, a page at a time. |
| Blocklist, remove one or several | Shared. | Done | `activity.dart` `blocklist`, `unblock`; `history_test.dart` group blocklist | none | |

### Wanted, calendar, Home

| Lidarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Wanted: missing and cutoff unmet; search one, several, all | With the count and the confirmation; each row names "Artist - Album" with state. | Done | `packages/modules/lidarr/lib/src/adapters/overview.dart` `LidarrWantedAdapter`; `test/contract/wanted_test.dart`; `apps/arr_client/lib/features/wanted`; `apps/arr_client/test/features/wanted/wanted_screen_test.dart` | none | |
| Wanted sort keys, monitored filter, last searched, Monitor selected | Sort by release date, album title, artist or last searched, either way; monitored or unmonitored; each row says when the album was last searched ("Never searched" otherwise) and its release date; select albums and Monitor or Unmonitor them, confirmed, one `PUT album/monitor`. | Done | `packages/modules/lidarr/lib/src/adapters/overview.dart` `LidarrWantedAdapter` (`WantedControls`); `test/contract/wanted_controls_test.dart`; `apps/arr_client/test/features/wanted/wanted_albums_test.dart` | none | No date-added sort: the album record carries no `added` field to show. Checked on 3.1.6.5079 only. |
| Calendar of album releases (day, week, month, agenda) | One event per album at its release date, in device time; state colours; options and legend shared. | Done | `overview.dart` `LidarrCalendarAdapter`; `test/contract/calendar_test.dart`; `apps/arr_client/lib/features/calendar`; `apps/arr_client/test/features/calendar` | none | |
| Calendar options: Show unmonitored | Sent to the server. | Done | `packages/servarr/lib/src/overview/servarr_calendar.dart` `events`; `calendar_test.dart` | none | Tag filter: Lidarr events carry no tags. |
| Cover on calendar tiles and Home (Coming up, Recently added, Downloaded today) | The square album cover, with the state badge; the icon when there is no image. | Done | `adapters/overview.dart`; `apps/arr_client/lib/features/calendar/calendar_tiles.dart`; `test/contract/calendar_test.dart`; `apps/arr_client/test/features/calendar/calendar_covers_test.dart` | none | |
| Downloaded today and recently added on Home (titles) | History since, `trackFileImported`; "Artist - Album" titles. | Done | `overview.dart` `_importTitle`; `calendar_test.dart` groups recently added, imported on a day | none | |
| Service page dashboard | Needs attention, Upcoming releases (album covers), Downloading now (live progress), Recently added, This week, Your music (artists, albums, tracks on disk, missing tracks) and the shortcuts, in the state colours with icon and word. | Done | `apps/arr_client/lib/features/home/dashboard/music_dashboard.dart`, `music_stats_block.dart`; `apps/arr_client/lib/features/home/service_page.dart`; `apps/arr_client/test/features/home/music_dashboard_test.dart` | none | Reads only the library, the queue, the calendar and the history already read. |
| iCal feed address | Not offered. | Out of scope | owner decision: no iCal address | none | |

### System and statistics

| Lidarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Health and disk space | Read only, on Home and the service page. | Done | `lidarr_module.dart` (`LidarrSystemAdapter`); `packages/modules/lidarr/test/contract/health_test.dart` | none | |
| Status, root folders, tasks, scheduled tasks, updates, events | A Status entry among the shortcuts of the service page opens the shared Status page (about, health, disk space, root folders with free space) and from it Scheduled tasks, Updates and Events with a level filter; read only. | Done | `packages/modules/lidarr/lib/src/adapters/system.dart` (`LidarrSystemAdapter`); `lidarr_module.dart` (`HealthProvider`); `packages/modules/lidarr/test/contract/system_test.dart` (recorded `command_list`, `system_task`, `update_list`, `log_info`, `log_warn`); `apps/arr_client/test/features/home/music_system_entry_test.dart` | none | No Test, Restart, Update or Backup (FR-019). Lidarr's root folders carry no unmapped folders, so none is counted. |
| Statistics | Totals (artists, monitored, albums, tracks on disk, missing tracks, size), tracks on disk against missing in the state colours, artists by quality profile, size by artist (top ten), artists by type and by tag; each figure opens the library filtered to it; Show as table. | Partial | `apps/arr_client/lib/features/statistics/music_statistics_screen.dart`, `music_statistics_logic.dart`; `apps/arr_client/test/features/statistics/music_statistics_screen_test.dart` | #420 | Albums by type is not offered: the artist read carries no album types, and `GET album` takes one artist (`LidarrApi.albums`), so counting them would ask the server once per artist. Artists by type (person, group) is shown instead. |
| Notifications: imported, needs attention, health | Shared engine fed by Lidarr's history, queue and health. | Done | `packages/core/lib/src/background/notification_engine.dart`; `apps/arr_client/integration_test/notifications_test.dart` | none | Fake only; Lidarr not run on a real server (#414). |
| Writes limited to the allow-list | No server configuration written. | Done | `packages/modules/lidarr/test/allow_list.dart`, `test/contract/allow_list_test.dart` | none | FR-019. |

### Out of scope

| Lidarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Settings pages: media management, profiles, metadata profiles, custom formats, indexers, download clients, import list exclusions, tags, general, UI | Server configuration. | Out of scope | FR-019 | none | Quality and metadata profiles and tags are read for naming and choosing only. |
| Restart, shutdown, backup, restore, update from the app | Not offered. | Out of scope | FR-019; `docs/decisions/` 2026-12-05 (the Sonarr system pages of #283) | none | |

## 4. Open issues

- #411, #412, #413, #414 (P1) and #415 to #422 (P2), opened with this document; none duplicates an open issue or a decision. The open issues #27, #114, #164 and #259 are not about Lidarr.
- #110 and #136 (Lidarr manual import and guards on destructive actions) are closed and their rows are Done.

## 5. Verification: what is not verified

Lidarr is unverified: the verification matrix says "Unverified, None" for 2.0 and no round on a real server is recorded in the release checks. Every Done row above rests on code and on tests against fakes or the recorded 3.1.6.5079 and 2.0.7.3849 fixtures. Nothing was run on a release build, on a phone or with TalkBack. #414 asks for the rounds, the release notes and the device checklist.
