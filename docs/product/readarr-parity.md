# Readarr parity: what Readarr does, what the app does, what is left

Status: product owner reading of `main` at f47174bc (2026-12-08); the rows of #477, #478, #479, #480, #481, #482, #483, #485 and #486 were updated with their changes, whose checks on throwaway servers are in `docs/decisions/`. Nothing was run for the reading itself, on a device or against a server, and neither upstream program was built or started: every row was checked by locating the code, and the test that covers it where there is one. Where a row says Done, the files named were found; the tests run against fakes and against recorded Readarr 0.4.18.2805 and Bookshelf 0.4.21.182 values (`packages/modules/readarr/test/fixtures`), not against a phone and not against a real server.

## 1. How this was made

- Upstream read: the source of [Readarr/Readarr](https://github.com/Readarr/Readarr) at 0b79d300 (2025-06-27, the retirement announcement; `frontend/src` and `src`), and of the fork [pennydreadful/bookshelf](https://github.com/pennydreadful/bookshelf) at 3ac41f7e (2026-09-11).
- Source read here: `packages/modules/readarr` (adapters, api, models, screens, contract and widget tests, fixtures), `packages/core`, `packages/servarr`, `apps/arr_client/lib/features`, `docs/wiki/Music-and-books.md`, `docs/verification-matrix.md`, and the issues.
- The format and the status words are those of [lidarr-parity.md](lidarr-parity.md): Done (the code on `main` delivers the row), Partial (some of it is on `main`; the Note says what is not), Missing (nothing on `main`), Out of scope (an owner decision or FR-019; the Note cites it).
- "Shared" means code in `apps/arr_client`, `packages/core`, `packages/servarr` or `packages/ui` that the Readarr module feeds; its tests use fake modules.
- Rule for scope: the app is for using the services (constitution principle I, FR-019). The owner decision of 2026-12-05 (#261, #268) applies: no editing of a path and no moving of files; a server-side rename with a preview and a confirmation is allowed. No iCal address. Importing existing items is in scope.
- Every Missing and Partial row names the issue that carries it (#477 to #486, opened with this document).

## 2. Summary

| Status | Rows |
|---|---|
| Done | 80 |
| Partial | 0 |
| Missing | 0 |
| Out of scope | 8 |
| Total | 88 |

Left, in one place:

- P1: none. #480 ran the adapters against real servers; no screen or device was run.
- Already there: connection and version checks, add of an author, manual import with its deletion warning, interactive search and grab, delete of authors, books and files, queue actions, mark failed, wanted lists with their controls, history and blocklist filters, import lists, offline cache, health and disk space, notifications.

## 3. Upstream's retirement and metadata lookups

- The Readarr README announces the retirement (commit of 2025-06-27): "the project's metadata has become unusable", the team will not repair it, third-party mirrors exist and are unsupported, the most popular being [rreading-glasses](https://github.com/blampe/rreading-glasses).
- Stock Readarr asks `https://api.bookinfo.club/v1/` (`src/NzbDrone.Common/Cloud/ReadarrCloudRequestBuilder.cs`) unless another address is set on the hidden Settings, Development page (`MetadataSource/MetadataRequestBuilder.cs`). On 2026-12-08 that name did not resolve from a test container (#479).
- A name search asks `goodreads.com/book/auto_complete` and then the metadata service for the details; most failures become an empty list (`MetadataSource/BookInfo/BookInfoProxy.cs` `Search`). With two or more autocomplete hits the details come from one `book/bulk` request, and an HTTP error answer there is reported as an error. A search by `author:` or `work:` id also returns an empty list when the metadata service answers with an error (`SearchByGoodreadsAuthorId` and `SearchByGoodreadsWorkId` catch `BookInfoException`); only a failure to connect surfaces as an error. An add (`AddAuthorService.cs`, `AddBookService.cs`) and a refresh need the metadata service and fail without it. The library, queue, history and calendar are read from the server's own database.
- The rreading-glasses README says to set the provider source to `https://api.bookinfo.pro` (Goodreads data) or `https://hardcover.bookinfo.pro` (Hardcover data; needs its own build and a new database).
- Bookshelf has no `bookinfo.club` default: it takes `METADATA_URL` (its Dockerfile and `ConfigService.cs` default to `https://api.bookinfo.pro`), publishes `softcover` (Goodreads) and `hardcover` images, sends the name search to that service too, and reports a failure of that search call as an error instead of an empty list. Its id lookups and single-result detail lookup turn error answers into an empty list as upstream does, and a bulk detail error is reported, also as upstream does.
- The module's recordings show the same difference: a search with metadata down is `[]` from 0.4.18.2805 and an error body from 0.4.21.182.
- For the app: lookups and adds work only as far as the user's server has a working metadata source. The app cannot set it (FR-019) and cannot tell an empty answer from a broken source on stock Readarr, so it says only that the source may be the cause (#479).

Other Bookshelf differences that matter to a client: `PUT book` moves every file of the book to the newly monitored edition (`Readarr.Api.V1/Books/BookController.cs`; the app says so before an edition change, #483); it adds a Hardcover import list (#486). It reports `appName` Readarr, so the app adds both as Readarr and tells them apart only for that confirmation, by `packageAuthor` and the version.

## 4. Feature by feature

### Connection and versions

| Readarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Connect with the API key, name and version | Probe `api/v1/system/status`, port 8787, key in `X-Api-Key`. | Done | `packages/modules/readarr/lib/readarr_module.dart` (`probe`); `test/contract/probe_test.dart` | none | Bookshelf is added as Readarr. |
| Failure classes | Wrong service, rejected key, proxy page, rejected host name, no answer. | Done | `readarr_module.dart` `_classify`, `_readStatus`; `probe_test.dart` | none | |
| Minimum 0.4, newer than tested | Older refused, newer allowed with a notice. | Done | `readarr_module.dart` `_descriptor`; `probe_test.dart` | none | The tested version named is Bookshelf's 0.4.21.182. |
| Contract fixtures of both servers | A full set of 0.4.18.2805; of Bookshelf 0.4.21.182 the status, authors, books, editions and search, and (#480) the queue, manual import, history, blocklist, files, Wanted, releases, rename and retag previews and a rescan. | Done | `test/fixtures`; `test/contract/bookshelf_test.dart`, `bookshelf_activity_test.dart` | none | Bookshelf has no recordings of the add, of import lists or of a download that transfers. |
| Real-server rounds, release notes, wiki, device checklist | One adapter round on 0.4.18.2805 and Bookshelf 0.4.21.182 on 2026-12-09; release notes of v0.6.0-beta.1; the wiki and a device checklist with every box empty. | Done | `docs/verification-matrix.md`; `docs/release-checks.md` (Readarr and Bookshelf against real servers); `docs/release-notes/v0.6.0-beta.1.md` | none | No screen and no device was run; the matrix says Partly verified. |

### Library

| Readarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Author index: poster grid, list, overview | Grid, list and overview of authors with display options. | Done | `features/library/library_view_body.dart` `_rich`; `apps/arr_client/test/features/library/books_library_test.dart` | none | Shared layouts. |
| Books index: every book with its cover | A Books view beside Authors: cover, title, author, series and state; opens the book page; sorts and filters. | Done | `adapters/library.dart` `ReadarrBookShelf`; `features/library/books_section.dart`; `test/contract/shelf_test.dart`; `books_library_test.dart` | none | Three reads for the whole library. |
| Author state on each tile | Downloaded, Partly downloaded, Missing, Unmonitored, Unreleased, Downloading, Needs attention. | Done | `lib/src/models/library_record.dart` `authorState`; `test/contract/library_test.dart`, `state_test.dart` | none | Shared queue rule. |
| Tile facts: Continuing or Ended, books on disk of books, progress bar | Status with icon and word; coloured bar of books on disk of books wanted. | Done | `features/library/library_details.dart` `progressOf`; `books_library_test.dart` | none | |
| Sort keys of the author index | First and last name, monitored status, profiles, next and last book, added, books, book progress, size, rating, path, tags. | Done | `adapters/library_ordering.dart`; `test/contract/shelf_test.dart` | none | |
| Quick and facet filters | Monitored, Missing, Continuing, Ended, genre, metadata profile, quality profile, tag. | Done | `adapters/library_ordering.dart`; `shelf_test.dart` | none | The custom filter builder's date, count, size, path and rating rules are not offered. |
| Fast scroll handle, saved filters | Shared. | Done | `library_fast_scroll.dart`, `saved_filters_data.dart` | none | Shared. |
| Update all, RSS sync, Search all missing | Each confirmed in book words, with progress and outcome. | Done | `adapters/manage.dart` `ReadarrCommandAdapter`; `test/contract/library_commands_test.dart`; `apps/arr_client/test/features/server_commands/server_commands_books_test.dart` | #484 | |
| Missing count on the Home tile | A red "N missing" chip with an icon on the tile of this service while any books are missing, nothing while there are none or it could not be read; one `wanted/missing` read of one row per instance (`LibraryCommands.missingCount`), refreshed by the pull-down. | Done | `apps/arr_client/lib/features/home/dashboard/missing_board_data.dart`; `service_tiles_data.dart`; `service_tiles.dart`; `apps/arr_client/test/features/home/missing_tile_test.dart`; `docs/decisions/2026-12-16-service-tiles-missing-count.md` | #678 | |
| Needs attention band on Home | A band at the top of both views of Home with one row for each cause across the services (signed out, cannot be reached, health errors and warnings, downloads that failed or are stuck, requests waiting, errored torrents), red or orange with an icon and words, at most five rows then "N more", and a green "Everything is working" line only once every service has answered. Readarr contributes its connection, its health and its queue. The downloads that need attention are one row for all services, counted as the Warning filter of Activity counts them, and open it. | Done | `apps/arr_client/lib/features/home/attention_band.dart`, `attention_data.dart`; `apps/arr_client/test/features/home/attention_band_test.dart`, `attention_data_test.dart` | #725 | Reads only what the tiles read; no write. `docs/decisions/2026-12-16-home-needs-attention-band.md`. |
| Queue split on the Home tile | The tile counts the queue as downloading (purple, downloading icon), needs attention (red with an error icon when any entry failed or is in error, otherwise orange with a warning icon) and waiting (neutral, clock icon), and says how many were marked as seen; a count of zero is left out and a failed, blocked or stuck entry is not counted as downloading, and that includes an entry with status failed or downloadClientUnavailable and tracked state importing, which `QueueEffect` counts as needing attention. A tap on the attention pill opens Activity with the Warning filter on. The classification is `QueueEffect` through `QueueTally`, the same as the Activity badge and the Warning filter. | Done | `packages/core/lib/src/models/queue_view.dart` (`QueueTally`); `apps/arr_client/lib/features/home/service_tiles_data.dart`; `service_tiles.dart`; `apps/arr_client/test/features/home/queue_tile_test.dart`; `docs/decisions/2026-12-16-service-tile-queue-split.md` | #724 | |
| Select mode: edit authors | Monitored, quality profile, metadata profile, Monitor new books and tags (`PUT author/editor`). | Done | `adapters/manage.dart` `bulkEdit`; `shelf_test.dart`; `books_library_test.dart` | none | No root folder (out of scope). |
| Select mode: Monitoring (Bookshelf page), Rename, Delete | `POST bookshelf`, `RenameAuthor` and `DELETE author/{id}` for each; files and exclusion off by default. | Done | `adapters/manage.dart` `bulkMonitoring`, `bulkRename`, `bulkDelete`; `shelf_test.dart`; `books_library_test.dart` | none | `DELETE author/editor` is not used: it keeps files when asked to delete them. Rename is not sent while the server has renaming off, or its naming setting cannot be read. |
| Search a Missing author or a selection | Confirmed `AuthorSearch`. | Done | `adapters/manage.dart` `ReadarrCommandAdapter.search`; `test/contract/command_test.dart`; `manage/selection_actions.dart` | none | Shared selection. |
| Library read and offline copy | `GET author` and the queue, and `GET book` for the Books view; kept for offline use with its age. | Done | `adapters/library.dart`; `test/contract/library_test.dart`, `shelf_test.dart` | none | Not tried with a large library on a server. |
| Table view and column picker | Not offered on phones. | Out of scope | `docs/decisions/` 2026-12-05 (#258) | none | |

### Author page

| Readarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Poster, overview, state, size, profiles, tags, path | Read only sections. | Done | `lib/src/screens/author_detail.dart`; `test/widget/author_screens_test.dart` | none | |
| Header facts: status, rating, genres, links, fanart, next and last book | Shown; missing values are left out; links are web addresses only; next and last book are worked out from the book list because the server's last book is unreliable. A **New books** fact says All new books, No new books or Only newer books (No new books in an orange chip with a warning icon, the sentence that new books will not reach Wanted and an Edit author button; a value the server does not send reads Not read, never a guessed default). | Done | `author_detail.dart`; `screens/page_facts.dart` `authorFacts`; `test/widget/author_pages_test.dart`; `test/contract/page_test.dart`; `ui` `NewItemsFact`; `author_new_books_test.dart` | #482 | |
| Previous and next author arrows | Header. | Done | `lib/src/screens/author_steps.dart`, `author_detail.dart`; `test/widget/author_steps_test.dart`, `test/contract/author_steps_test.dart`; #672 | #672 (open) | Previous author and Next author under the header step through the saved library in sort name order (lower case, ties as the library list breaks them), replace the page and ask the server for nothing; they are left out at the ends, for one author and when no library is saved. |
| Books of the author | A list with cover, series text, year and state, newest first. | Done | `author_detail.dart` `_BookRow`; `author_screens_test.dart` | none | |
| Series tab | Books grouped by series in series order, or by release date; read once, only when chosen; a failure says so and keeps the list. | Done | `screens/author_books.dart`; `adapters/series.dart`; `test/widget/author_pages_test.dart`; `test/contract/page_test.dart` | #482 | |
| Other books of the series on the book page | A Series section with the series name and Book N of M, then a lazy strip of portrait covers in series order, each with its place, title and state (a colour, an icon and a word); the open book marked This book in its place; a tap opens a book; a book the phone has not saved shows its place and State not read and still opens (the series read lists only books Readarr holds, so nothing claims a book is missing from the library); a book listed twice is one tile. One series read when the page opens; the books and states come from the saved library, and states older than a day are left out with a line saying so. A failure says why with Retry and keeps the page; a failed refresh keeps the strip and shows its age. At most 40 books: 39 and the open book, with the count of the rest. | Done | `screens/book_series.dart`, `book_series_controller.dart`, `book_detail.dart`; `test/widget/book_series_test.dart`; `test/contract/book_series_test.dart`; `docs/decisions/2026-12-17-readarr-series-strip-on-the-book-page.md` | #755 | No new write and no read per book. A book of another author in the series that the phone has not saved is shown by its place only. |
| Monitor switch and search on each book; edit several books | Each row has cover, release date, state, a monitor switch and a search that asks first; no request per row. Several books are edited from the Books shelf. | Done | `screens/book_row.dart`; `test/widget/author_pages_test.dart` | #482 | |
| Books as a shelf of covers | A button beside the order choice switches the books between rows and a shelf of portrait covers (rows by default; the choice is remembered for the profile like the library's list or grid): the same order and series groups, the series name above its covers; each cover with its title in full, the year, the place in the series, the state as an icon, a word and its colour; a tap opens the book and a 48 dp menu button has the monitored switch and the search. Two columns at 320 dp, more when wider, one at large text; a lazy grid for each group. | Done | `packages/modules/readarr/lib/src/screens/book_covers.dart`, `books_layout.dart`, `author_books.dart`; `packages/core/lib/src/preferences/covers_layout.dart`; `packages/modules/readarr/test/widget/book_covers_test.dart`; `packages/core/test/preferences/preferences_repository_test.dart` group albums layout; `docs/decisions/2026-12-16-readarr-book-covers-toggle.md` | #708 | No new read or write: the books and series are the ones the page reads. The rows stay and are the default. |
| Filter the books of an author to Missing, Monitored or Unmonitored, with counts | Chips above the books: All, Missing, Monitored and Unmonitored, each with its count ("Missing 4") and a spoken label ("Missing, 4 books"), each at least 48 dp high and wrapping at large text. Missing is released, monitored and without a file; selected, it has the Missing colour, an icon and the word. A line says "N of M books" while a filter is on. The filter applies to the rows, to the shelf of covers and to the series groups (a series heading stays only when one of its books matches, with its "N of M books on disk" unchanged). A filter that matches nothing says "No missing books" (or the same for Monitored and Unmonitored) with a button Show all; when the books shown are saved ones that could not be read again it says they may be out of date and never says "No missing books"; when the books could not be read there are no chips. The filter is kept per author while the app runs (every author starts on All). | Done | `packages/modules/readarr/lib/src/screens/book_filter.dart`, `author_books.dart`; `packages/modules/readarr/test/widget/book_filter_test.dart`, `book_filter_logic_test.dart`; `docs/decisions/2026-12-17-readarr-book-filter.md` | #757 | No new read or write: the counts are of the books the page read, which is every book of the author (the read is not paged). The choice is not saved between runs; the rows or covers choice is. Widget tests only; the release check **Filter the books** is unticked. |
| Monitored switch, search automatically, refresh, rescan | Reverts on refusal; commands followed. | Done | `screens/readarr_actions.dart`; `test/widget/author_actions_test.dart`; `test/contract/command_test.dart`, `monitor_test.dart` | none | |
| Monitor option of an author | `POST bookshelf` from the edit sheet. | Done | `adapters/manage.dart` `applyMonitorOption`; `test/contract/monitor_test.dart` | none | |
| Edit quality profile, metadata profile, tags | Only the changed fields. | Done | `adapters/manage.dart` `edit`; `test/contract/edit_test.dart` | none | No path field. |
| Edit: monitor new books | All, none or only newer books; sent only when changed. | Done | `manage/edit_sheet.dart`; `adapters/manage.dart` `edit`; `test/contract/edit_test.dart`; `apps/arr_client/test/features/library/manage_author_test.dart` | none | #477. |
| Delete author | Files and import list exclusion off by default; size named. | Done | `adapters/manage.dart` `delete`; `test/contract/delete_test.dart`; `manage/delete_dialog.dart`; `apps/arr_client/test/features/library/manage_author_test.dart` | #482 | Names the folder, book files and size. |
| Author history | On the page and Show all. | Done | `adapters/activity.dart`; `test/contract/history_test.dart` | none | |
| Interactive search for an author | Release list with grab. | Done | `adapters/manage.dart` `ReadarrReleaseAdapter`; `test/contract/release_test.dart` | none | |
| Edit the path, move files, change the root folder | Never offered. | Out of scope | `docs/decisions/` 2026-12-05 (#261, #268) | none | Owner decision. |

### Book page, editions and files

| Readarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Cover, author link, series, year, state, size, overview | Read only. | Done | `lib/src/screens/book_detail.dart`; `author_screens_test.dart` | none | |
| Book facts: release date, rating, pages, genres, disambiguation, links | Shown with the series; the description and pages come from the monitored edition when the book has none. | Done | `book_detail.dart`; `screens/page_facts.dart` `bookFacts`; `test/widget/author_pages_test.dart` | #482 | |
| Monitored switch, searches, refresh, delete book | `PUT book/monitor`, `BookSearch`, `RefreshBook`, `DELETE book/{id}`. | Done | `adapters/manage.dart`; `test/contract/monitor_test.dart`, `command_test.dart`, `delete_test.dart` | none | |
| Editions list | Title, format, language, publisher, pages, date, ISBN and ASIN, the monitored one marked. | Done | `book_detail.dart` `_EditionRow`; `test/contract/editions_test.dart`; `test/widget/editions_files_test.dart` | none | |
| Choose the edition; automatically switch edition | Confirmed with what Readarr or Bookshelf does to the files; not sent during the first scan of the author. | Done | `adapters/book_editor.dart` `setEdition`; `screens/edition_page.dart`; `test/contract/editions_test.dart`; `test/widget/editions_files_test.dart` | #483 | The server is told apart by its status; an unrecognised one gets both behaviours named. |
| Book files: quality, cutoff, size, date added, audio facts | Quality with the cutoff (icon and words), date added, size, path and the audio facts the server sends. | Done | `screens/book_file_card.dart`; `models/media_record.dart` `readFile`; `test/widget/author_pages_test.dart` | #482 | The cutoff is the server's flag; it is not worked out here. |
| Change the quality of a file | Confirmed with the file named (`PUT bookfile/editor`). | Done | `adapters/book_editor.dart` `setQuality`; `test/contract/editions_test.dart` | #483 | |
| Delete a book file | Confirmed; the list is checked first. | Done | `readarr_actions.dart` `deleteBookFile`; `delete_test.dart` | none | |
| Preview rename and retag, run them | On the author and the book: ticked files, confirmation, the preview read again, progress to the end. | Done | `adapters/files.dart`; `screens/files_preview_page.dart`; `test/contract/files_test.dart`; `test/widget/editions_files_test.dart` | #483 | No path is typed or sent. No rename while Rename books is off on the server or cannot be read. No retag of a file in a Calibre library or one that cannot be placed; the confirmation warns when the server scrubs tags. Calibre books were not tried. |
| Book history | Paged history of the book. | Done | `readarr_api.dart` `bookHistory`; `history_test.dart` | none | |
| Saved data while the server is down, item deleted elsewhere | Age shown, actions off; a gone item leaves. | Done | `screens/cached_item_controller.dart`; `author_screens_test.dart` | none | |
| Accessibility of the author and book screens | Tap targets and labels at 320 dp and 200% text. | Done | `author_screens_test.dart` ("both screens fit a small phone") | none | Light, dark and true black are not each tested. |

### Add, import and discover

| Readarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Lookup of authors and books, also by `isbn:`, `asin:` and id | `GET search`; items in the library marked. | Done | `adapters/lookup.dart`; `test/contract/lookup_test.dart` | none | The prefixes are passed as typed. |
| Lookup tile facts: series, rating, disambiguation, status | Books: series and position, rating, disambiguation, genres, pages; authors: disambiguation, rating, status. | Done | `lookup.dart` `_facts`; `test/contract/metadata_test.dart`; `apps/arr_client/test/features/search/search_screen_test.dart` | none | #479. |
| Saying that the metadata source is not working | An empty answer and an error of a search or add name it as a possible cause, with a link to the wiki. | Done | `readarr_api.dart` `_namingMetadata`; `search_screen.dart`; `test/contract/metadata_test.dart` | none | #479. A possible cause only; see section 3. |
| Add author: root folder, profiles, monitor option, tags, search | Last choices preselected; search off by default. | Done | `lookup.dart` `_addAuthor`; `test/contract/add_test.dart`; `apps/arr_client/test/features/search/add_test.dart` | none | |
| Add: monitor new books | Offered when an author, or a book of a new author, is added. | Done | `search/add/add_draft.dart`; `lookup.dart` `_newAuthor`; `test/contract/add_test.dart`; `apps/arr_client/test/features/search/add_test.dart` | none | #477. |
| Add one book, also of a new author ("Only This Book") | Only this book (the default) or All books for a new author; a second book is not sent while the author is first scanned. | Done | `lookup.dart` `_addBook` (`booksToMonitor`), `_heldAuthor`; `test/contract/add_test.dart`; `apps/arr_client/test/features/search/add_test.dart` | none | #477. |
| Added elsewhere meanwhile | Says so and offers to open. | Done | `lookup.dart` `_add`; `add_test.dart` | none | |
| Import existing books: unmapped files, Add missing authors, match a file | Unmatched files on the service page: Add missing authors, import a file where it is, delete. | Done | `adapters/unmapped.dart`; `screens/unmapped_files_screen.dart`, `match_file_screen.dart`; `test/contract/unmapped_test.dart`; `test/widget/unmapped_files_test.dart` | none | Not for files in a Calibre library or outside every root folder. |
| Import lists (read only) | Source, automatic add, what it monitors, search, quality and metadata profile and folder, from the Readarr page. | Done | `adapters/lookup.dart` `importLists`; `test/contract/controls_test.dart`; `apps/arr_client/test/features/import_lists/books_import_lists_test.dart` | none | Goodreads, Hardcover (Bookshelf), LazyLibrarian and Readarr lists. |
| Discover books | Not offered. | Out of scope | `features/discover/discover_page.dart` | none | The discovery source is Seerr, which has no books. |
| Add import lists, root folders, profiles, metadata source, Calibre | Server configuration. | Out of scope | FR-019 | none | |

### Activity

| Readarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Queue with progress, time left, quality, client, state; Needs attention | Combined queue, unmatched downloads included. | Done | `adapters/activity.dart` `ReadarrQueueAdapter`; `test/contract/queue_test.dart` | none | Shared attention rule on the queue tab. |
| Queue entries name the author and book with the cover | "Author - Book" with the cover above the release name; an unmatched download keeps the release name. | Done | `readarr_api.dart` `queue`; `models/queue_record.dart`; `test/contract/queue_test.dart` | none |  |
| Remove, remove several, grab now | Confirmed, sent once. | Done | `activity.dart`; `queue_test.dart` | none | |
| Manual import from a queue entry | Author, book and edition pickers, deletion warning. | Done | `activity.dart` (`ImportEditions`); `test/contract/editions_test.dart`, `manual_import_test.dart`; `apps/arr_client/test/features/activity/manual_import/editions_test.dart` | #483 | The edition is used for every file of the book. |
| Manual import of any folder | Not offered: it needs a typed path. | Out of scope | `docs/decisions/` 2026-12-05 (#261, #268) | none | |
| History overall and per author and book; mark as failed | Newest first. | Done | `activity.dart` `ReadarrHistoryAdapter`; `history_test.dart` | none | |
| History event words | Every Readarr event has its own word and icon, on the History tab and on the author and book pages. | Done | `screens/labels.dart`; `packages/servarr/lib/src/records/history_record.dart`; `test/widget/event_labels_test.dart` | none |  |
| History and Blocklist name the author and book | "Author - Book" with the cover; a blocklist entry whose book cannot be read names the author. | Done | `history_record.dart` `embeddedSubject`; `adapters/activity.dart`; `test/contract/history_test.dart` | none |  |
| History and Blocklist filters | History by kind of event and quality, blocklist by protocol. | Done | `adapters/activity.dart` `ReadarrHistoryAdapter`; `test/contract/controls_test.dart` | none | The server ignores quality and protocol, so both are applied on the device. |
| Blocklist, remove one or several | Shared. | Done | `activity.dart` `blocklist`, `unblock`; `history_test.dart` | none | |

### Wanted, calendar, Home

| Readarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Wanted: missing and cutoff unmet; search | Book rows with author, state and cover; search one or several. | Done | `adapters/overview.dart` `ReadarrWantedAdapter`; `test/contract/wanted_test.dart` | none | |
| Wanted sort, monitored filter, last searched, Monitor selected | Release date, title, author or last searched; monitored or unmonitored; release date and last search on each row. | Done | `adapters/overview.dart` `ReadarrWantedAdapter`; `test/contract/controls_test.dart`; `apps/arr_client/test/features/wanted/wanted_books_test.dart` | none | |
| Calendar of book releases | One event per book on its date; shared views. | Done | `overview.dart` `ReadarrCalendarAdapter`; `test/contract/calendar_test.dart` | none | |
| Calendar option: Show unmonitored | Sent to `GET calendar`; a book of an unmonitored author reads Unmonitored. | Done | `overview.dart` `events`; `test/contract/calendar_test.dart` | none |  |
| Covers on the calendar and Home | Book covers with the state badge. | Done | `overview.dart`; `test/contract/calendar_test.dart`; `apps/arr_client/test/features/calendar/calendar_covers_test.dart` | none | Imports use the web address of the cover. |
| Downloaded today and recently added (titles) | "Author - Book". | Done | `overview.dart` `_importTitle`; `calendar_test.dart` | none | |
| Service page dashboard | Needs attention, upcoming books, downloading, missing, recently added, this week and book counts. | Done | `features/home/dashboard/book_dashboard.dart`; `apps/arr_client/test/features/home/book_dashboard_test.dart` | #484 | |
| Missing shelf on the service page | A red "Missing" shelf after Downloading: up to 8 monitored, released books with no file, newest release first, each card with the portrait cover (a placeholder while third-party artwork is off), "Author - Book", the series when known, the release year, the word Missing with its icon, and a Search button that sends the existing book search (one book, as Wanted does, no confirmation for one); a header with the total and **See all missing** to Wanted; hidden while nothing is missing; a failed read shows Retry. One `wanted/missing` read per instance (the Wanted read, page of 50), refreshed by the pull-down. | Done | `apps/arr_client/lib/features/home/dashboard/missing_block.dart`, `missing_shelf_data.dart`, `dashboard_logic.dart` (`missingShelf`); `apps/arr_client/test/features/home/missing_books_shelf_test.dart`; `packages/modules/readarr/test/contract/wanted_test.dart`; `docs/decisions/2026-12-17-readarr-missing-shelf.md` | #754 | Missing and released are the state `bookState` gives the book. The shelf and the Home tile counter (#678) read `wanted/missing` separately. |
| iCal feed address | Not offered. | Out of scope | owner decision: no iCal address | none | |

### System, statistics and out of scope

| Readarr feature | What the app does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Health and disk space | Read only: health on Home, the service page and Status, disk space on Home and Status. | Done | `adapters/system.dart` (`ServarrHealth`); `test/contract/health_test.dart` | none | |
| Status, root folders, tasks, updates, events | Read only pages. | Done | `adapters/system.dart`; `test/contract/system_test.dart`; `apps/arr_client/test/features/status/readarr_system_test.dart` | #484 | |
| Statistics | Totals, on disk against missing, profiles, largest authors and tags; figures open the library. | Done | `features/statistics/book_statistics_screen.dart`; `apps/arr_client/test/features/statistics/book_statistics_test.dart` | #484 | |
| Statistics: Most missing | A card of the ten monitored authors with the most missing books, biggest gap first, ties by title; each row has the name, "N books missing" with the Missing icon and a bar of missing over monitored books, and opens the author; Show as table; no card when nothing is missing. | Done | `features/statistics/book_missing_card.dart`, `book_statistics_logic.dart` `authorGaps`; `apps/arr_client/test/features/statistics/book_statistics_test.dart`; #706 | #706 (open) | The gaps are those of the totals (monitored books only) and add up to the missing books figure; no new request or fixture. |
| Notifications: imported, needs attention, health | Shared engine fed by history, queue and health; downloads and imports named "Author - Book". | Done | `packages/core/lib/src/background/notification_engine.dart` | none | |
| Writes limited to the allow-list | No server configuration written. | Done | `test/allow_list.dart`, `test/contract/allow_list_test.dart` | none | FR-019. |
| Settings pages | Server configuration. | Out of scope | FR-019 | none | |
| Restart, shutdown, backup, restore, update | Not offered. | Out of scope | FR-019 | none | |

## 5. Open issues

- None. #477 to #486 were opened with this document and are done; #480 ran the adapters against real servers, and its device checklist has no box ticked.

## 6. Verification: what is not verified

Readarr and Bookshelf are partly verified: one adapter round on 0.4.18.2805 and 0.4.21.182 (2026-12-09, `docs/release-checks.md`), with no screen, no phone and no TalkBack. It found no defect of the app. It confirmed that a manual import deletes the files a book already has, that the server's rename with renaming off moves files out of their book folder (the app refuses), that Bookshelf's name search failed with its default metadata source, and that a Calibre library was not available. Every Done row about a screen rests on code and on tests against fakes or the recorded fixtures.
