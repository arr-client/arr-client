# Sonarr parity: what Sonarr does, what the app does, what is left

Status: product owner reading of Sonarr's frontend source (2026-12-05), brought up to date with `main` at v0.3.0-beta.1 (2026-12-06). The statuses below were checked by reading the source on `main`, the merged pull requests and the issues. Nothing was run on a device: see section 9 for what is not verified.

## 1. How this was made

- Source read: Sonarr release tag `v4.0.20.3014` (the latest Sonarr release tag, `frontend/src`, React with Redux) and the `develop` branch (v5, a TypeScript and React Query rewrite of the same screens; it adds the Statistics page, card layouts for small screens and text labels for calendar states). Note: the Sonarr repository also carries tags `v5.*` and `v6.*` that are Radarr releases; they were not used.
- Pages read: library index (posters, overview, table, sort, filter, options, select mode), add new and import, series details with seasons and episodes, episode modal, calendar with legend, options and iCal, activity (queue, history, blocklist), wanted, interactive search, manual import, settings (all pages, to classify), system (all pages), statistics (develop).
- Our side read, first pass: `apps/arr_client`, `packages/modules/sonarr`, `packages/servarr`, `packages/ui`, `docs/design/sonarr-ux-direction.md`, specs (`specs/001-arr-companion-app`, FR-019 and the out-of-scope list), all issues and pull requests (to #255).
- Update of 2026-12-06: every row was read again against `main` (the files named in the rows), the merged pull requests (#249 to #345), the issues #255 to #344, `docs/decisions/` and `specs/001-arr-companion-app/tasks.md`.
- Rule for scope: the app is for using the services (constitution principle I, FR-019). A Sonarr page that creates or edits server configuration is out of scope; a read-only view of it is in scope only when it helps daily use.
- Status words: Done (the code on `main` delivers the row), Partial (some of it is on `main`; the Note says what is not), Missing (nothing on `main`), Out of scope (an owner decision or FR-019; the Note cites it).

## 2. Summary

| Status | Rows |
|---|---|
| Done | 96 |
| Partial | 1 |
| Missing | 0 |
| Out of scope | 16 |
| Total | 113 |

All 30 stories (#256 to #285) have a merged pull request except #271, which the owner closed as won't do. Every story issue is closed except #650, which closes with its pull request: the Story column says open or closed for each, and section 4 lists them.

Left, in one place:

- #255 is done (#355): `ServiceStatusColors` is a view over `ItemStateColors`.
- #311 is done: the import lists view (#340) and the Discover genre and network chips (#402).
- #327 is done: the Continuing and Ended line is on every series tile, the progress bar option is series only, and a series has a colour key in its menu.
- #335 is closed (relative dates and 24 hour times are fixed by #343). The short and long date patterns and the server time zone display of #284 are out of scope (owner decision 2026-12-15).
- #337, #295, #303 and #286 are closed, and #344 is done (#356).
- #650 (previous and next series) is done in its pull request. Sonarr's calendar full colour is met.

## 3. Feature by feature

Refs are repository paths or pull requests. `Story` is the GitHub issue; `none` means no issue was written because nothing is left or the row is out of scope.

### Library

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Posters view | Grid of posters with title, monitored icon, quality profile, a progress bar (files over episodes, coloured by state) and one fact of the current sort. | Done | `apps/arr_client/lib/features/library/library_tiles.dart` (`PosterProgress`), `library_facts.dart`, `library_view_body.dart`; #326, #315, #305 | #257 (closed) | The grid is the default view. A tile no longer has a red or coloured fill or side bar: the state (Missing, Downloading, Downloaded and the rest) is a small chip on the poster with its icon and word, the colour key kept; list and overview rows keep the state line without a fill. A typographic tile stands in while artwork is off. Decision `docs/decisions/2026-12-23-calm-library-tiles.md`; the release check **Calm library tiles** is unticked. |
| Overview view | Poster beside the plot and info rows (network, profile, previous airing, added, seasons, path, size). | Done | `apps/arr_client/lib/features/library/library_overview_tile.dart`; #315 | #258 (closed) | Series only; Radarr keeps grid and list. |
| Table view with column picker | Selectable columns (banner, network, next airing, ... 25 columns). | Out of scope | `docs/decisions/` 2026-12-05 (#258): Sonarr's Table view is not offered on phones; its columns are sort keys and display options. Wide layouts use list and detail panes (#159). | none | Owner direction: graphic phone layouts, not a desktop table. |
| Sort menu (monitored status, title, network, language, profile, next airing, previous airing, added, seasons, episode progress, episode count, latest season, path, size, tags, rating) | Sort with direction, ties on title; empty values last. | Done | `packages/modules/sonarr/lib/src/adapters/library_ordering.dart` (`sonarrSortFields`: 16 keys); #305 | #256 (closed) | Language is a filter (#330), not a sort key. |
| Quick filters (All, Monitored, Unmonitored, Continuing, Ended, Missing episodes) | One tap filter menu. | Done | `apps/arr_client/lib/features/library/library_quick_filters.dart`, `sonarrQuickFilters`; #305 | #256 (closed) | |
| Custom filters / filter builder | Any field, any operator, saved with a name. | Done | Field filters on network, genre, series type, original language, status, year, certification, root folder, release group, seasons, added and next airing, any-of within a field and all-of across fields: `library_filter_sheet.dart`, `library_facets.dart`; #330. Named saved filters per profile in `view_preferences` (`saved_filters.dart`, `saved_filters_data.dart`). State, profile and tag filters as before. | #259 (closed) | No operator builder (owner direction: chips, not operators). Release groups come from `statistics.releaseGroups` of the series list. |
| View options (poster size, show title, monitored, profile, tags, search action, detailed progress) | Per view, remembered. | Done | `library_display_sheet.dart`, `library_display_data.dart`; #315 | #258 (closed) | Kept per profile and layout (`series-display` in `view_preferences`). |
| Jump bar | Letter or group bar beside the list. | Done | `library_fast_scroll.dart`, `library_fast_scroll_index.dart`; #329 | #260 (closed) | A handle with a bubble that follows the sort; offered from 30 titles. |
| What is next on a series tile | A series tile whose next episode is known says "Next: Wed 30 Dec" ("Next: Tomorrow" with relative dates on); a continuing series with none known, or one whose saved date is already past, says "No next episode known"; an ended series says nothing extra. Grid, list and overview, a grey icon with the words, a switch **Show what is next** in the display options, on by default, added to the line of a sort fact and wrapping at 200% and 300% text. | Done | `packages/core/lib/src/preferences/library_display.dart` (`LibraryDetail.next`); `apps/arr_client/lib/features/library/library_details.dart` (`nextEpisode`, `nextLine`), `library_tiles.dart`, `library_overview_tile.dart`; `apps/arr_client/test/features/library/library_next_episode_test.dart` | #811 | Beyond Sonarr's own poster view; keep. Read from the saved library (`nextAiring`), no new request; a library older than a day says so as before. A display layout saved before this keeps the switch off until it is turned on. The release check **What is next on a tile** is unticked; decision `docs/decisions/2026-12-18-library-what-is-next.md`. |
| Legend and library summary footer | Colour legend, series, ended, continuing, monitored, unmonitored, episodes, files, total size. | Done | `library_legend_sheet.dart` (`summaryOf`); #326, #340 (Continuing and Ended on tiles), `colour_key_sheet.dart` (colour key of a series) | #257 (closed), #327 (closed) | Complete series show one Downloaded green, the airing status is a word (decision 2026-12-05, #327). |
| Header search | Fuzzy search over title, alternate titles and ids from every page. | Out of scope | Owner decision 2026-12-15: the library's own search is enough (`docs/decisions/2026-12-15-sonarr-header-search-and-date-patterns-out-of-scope.md`). The library text field finds alternate titles, TVDB, TMDB and IMDb ids and the year (`apps/arr_client/lib/features/library/library_entry.dart`, `library_toolbar.dart`). | #259 (closed) | A search from every page is not built and will not be. |
| Update all, RSS sync | Toolbar commands. | Done | `apps/arr_client/lib/features/server_commands/`; #321 | #262 | Update all, RSS sync and Search all missing, each confirmed, with progress. |
| Missing count on the Home tile | A red "N missing" chip with an icon on the tile of this service while any episodes are missing, nothing while there are none or it could not be read; one `wanted/missing` read of one row per instance (`LibraryCommands.missingCount`), refreshed by the pull-down. | Out of scope | Owner decision 2026-12-19, "all the alerts need to stop": the tile no longer shows the count (discovery-first slice 5, alert-inventory T8). Missing stays in Wanted and on the service page shelf. `docs/decisions/2026-12-23-quiet-home-and-activity.md`; was `docs/decisions/2026-12-16-service-tiles-missing-count.md` | #678 | Removed from the tile; the read stays for the shelf. |
| Needs attention band on Home | A band at the top of both views of Home with one row for each cause across the services (signed out, cannot be reached, health errors and warnings, downloads that failed or are stuck, requests waiting, errored torrents), red or orange with an icon and words, at most five rows then "N more", and a green "Everything is working" line only once every service has answered. Sonarr contributes its connection, its health and its queue. The downloads that need attention are one row for all services, counted as the Warning filter of Activity counts them, and open it. | Out of scope | Owner decision 2026-12-19, "all the alerts need to stop": the band is gone (discovery-first slice 5, alert-inventory H1). Its content is on the Service health page (the row below) and the Needs a look chip of Activity; a signed out or unreachable service has a quiet line on Home (`apps/arr_client/lib/features/home/quiet_service_lines.dart`). `docs/decisions/2026-12-23-quiet-home-and-activity.md`; was `docs/decisions/2026-12-16-home-needs-attention-band.md`. | #725 | Removed. |
| Service health page in Settings | One page under Settings, Service health, that gathers what the services report as wrong, in a quiet style (words and icons, a small dot, no filled colour boxes): for each enabled service its own section with the connection (Reachable, Not reachable, Signed out, Checking, with Try again and Sign in again), the health checks with their level in words, the disks, the downloads that failed or are stuck (opening Activity with the Warning filter) and, for a torrent client, the torrents with an error or not moving, and a row to the system page for updates and tasks; a read that is loading, failed or old says so and never reads as no problems. Reads only what Home and the service pages read. Home is not changed by this page. | Done | `apps/arr_client/lib/features/status/service_health_screen.dart`; `apps/arr_client/test/features/status/service_health_screen_test.dart` | discovery-first slice 1 | `docs/decisions/2026-12-19-service-health-page.md`. |
| Needs a look chip in Activity, quiet Home | The first chip above the queue list, "Needs a look: N" with N as plain text (the count of downloads that need attention and are not marked as seen), applies the Warning filter and removes it when tapped again; while it is on, a quiet row at the top of the list has "Mark these as seen" (with the confirmation) and "Show N seen again". Home has no band, banner, trouble counters or colours on its tiles and no badge on Activity; a service that is not reachable has one quiet line with its reason (and "Review certificate" for a certificate), a signed out service the row "Sign in again to ..." and both say so in the services strip at the bottom of Home, which replaced the tiles and the Services and Overview switch (discovery-first slice 6). | Done | `apps/arr_client/lib/features/activity/queue/queue_controls.dart`, `queue_tab.dart`; `apps/arr_client/lib/features/home/quiet_service_lines.dart`, `services_strip.dart`; `apps/arr_client/test/features/home/quiet_home_test.dart`, `apps/arr_client/test/features/activity/queue/seen_alerts_test.dart` | discovery-first slice 5 | `docs/decisions/2026-12-23-quiet-home-and-activity.md`. |
| Queue split on the Home tile | The tile counts the queue as downloading (purple, downloading icon), needs attention (red with an error icon when any entry failed or is in error, otherwise orange with a warning icon) and waiting (neutral, clock icon), and says how many were marked as seen; a count of zero is left out and a failed, blocked or stuck entry is not counted as downloading, and that includes an entry with status failed or downloadClientUnavailable and tracked state importing, which `QueueEffect` counts as needing attention. A tap on the attention pill opens Activity with the Warning filter on. The classification is `QueueEffect` through `QueueTally`, the same as the Activity badge and the Warning filter. | Out of scope | Owner decision 2026-12-19, "all the alerts need to stop": the tile keeps only the plain "N downloading" and no longer counts what needs attention, waits or was marked as seen (discovery-first slice 5, alert-inventory T2 and T9). The Warning filter is the Needs a look chip of Activity (the row "Needs a look chip in Activity"). `docs/decisions/2026-12-23-quiet-home-and-activity.md`; was `docs/decisions/2026-12-16-service-tile-queue-split.md` | #724 | Removed. |
| What to watch tonight on Home | Nothing in Sonarr: a title to start with at the top of Home from what the calendar and the recent imports already say (a downloaded episode of today, an arrival of today or yesterday, an episode that airs today and is not downloaded yet, an import of the last 14 days), with its reason in words, one Open title button and a More picks sheet of up to six titles with Downloaded only, Both, Movies, Series and Something else. It changes once a day within the same reason and is never random. Nothing is claimed as downloaded unless the calendar says so; a failed read shows no pick. No new request. | Done | `packages/core/lib/src/discovery/tonight_pick.dart`; `apps/arr_client/lib/features/home/tonight_pick.dart`, `tonight_sheet.dart`, `tonight_feed.dart`; `packages/core/test/discovery/tonight_pick_test.dart`; `apps/arr_client/test/features/home/tonight_hero_test.dart`, `tonight_hero_calendar_test.dart`; `docs/decisions/2026-12-24-home-hero-and-tonight-picker.md` | none | Beyond Sonarr; discovery-first slice 7. Length and mood are not offered because Sonarr gives no such fact for the pick. Widget tests only; the release check **Home hero and what to watch tonight** is unticked. |
| What to watch tonight from the series you already have | Nothing in Sonarr: the More picks sheet has a second source, From my library, beside New and coming. It picks downloaded or partly downloaded series (and films of a Radarr library) from the library the Library tab saved on the phone, never a fresh list and with no request, so it also works offline. The order is a shuffle seeded by the local day, the same all day and another tomorrow; Something else steps four at a time. Each row shows the poster, title, year and the true reason "In your library", plus "added N days ago" only when Sonarr gave an added date. When no title is new, Home offers Pick something from my library; a profile with nothing saved is told so with a button to open Library, never "nothing to watch". The time the saved list was read always shows as "Read at". Home offers the button only when a library holds films or series. Each row also says the length of an episode and the first genre, and a How long choice (Any length, Short episodes under 30 minutes, and the Explore film lengths) limits the list without changing the day order (#991); rating and mood are not shown. | Done | `packages/core/lib/src/discovery/tonight_library.dart`; `apps/arr_client/lib/features/home/tonight_sheet.dart`, `tonight_feed.dart`; `packages/core/test/discovery/tonight_library_test.dart`; `apps/arr_client/test/features/home/tonight_library_test.dart`; `docs/decisions/2026-12-27-tonight-picker-picks-from-the-library.md` | #924 | Beyond Sonarr. A library never opened in the Library tab and a saved library with no title in it read the same and get the same line. Widget tests only; the release check **Tonight picker from my library** is unticked. |
| The service page opens like a browse page | Nothing in Sonarr: the page of a Sonarr service opens on the same hero as Home (the title to start with, picked by the tonight rule from this service only and only when it has artwork), a row of chips (Library, Calendar, Discover, Add, Wanted, Activity and More for the rest), then poster rails: Coming this week (today and the six days after), Recently added (one poster per series), Next up (the first coming episode of each series) and From your library (the first 20 titles by the sort of the Library tab, with See all opening the Library for this service). Downloading, Missing, Attention, Statistics, Health and the shortcuts sit below under one Service details heading, closed until opened. A rail with nothing in it is left out; a read that failed shows no rail and Service details says so; an old answer keeps its rail with the quiet Read at line. No new request. | Done | `apps/arr_client/lib/features/home/service_browse.dart`, `service_browse_logic.dart`, `service_details.dart`, `service_library_shelf.dart`, `service_page.dart`; `apps/arr_client/test/features/home/service_browse_test.dart`, `service_browse_logic_test.dart`; `docs/decisions/2026-12-27-service-page-opens-like-a-browse-page.md` | #933 | Beyond Sonarr; discovery-first. The library rail reads only the list the Library tab saved, so it appears after that tab has been opened once; Next up is the next coming episode, not the next unwatched one, because the app does not know what was watched. Widget tests only; the release check **The service page opens like a browse page** is unticked. |
| Explore your library by genre on Home | Nothing in Sonarr: Home ends with an Explore your library block of up to 8 genre choices taken from the saved library (most series and films first, at least 3 titles each, "Comedy, 14 titles"), each opening a page with a poster rail per kind, the shared state chip, no title twice, a "Read at" stamp and Retry. A series is offered no length because Sonarr's runtime is per episode. Read from the list the Library tab saved on the phone, no request, nothing drawn while it is unread, empty or failed. | Done | `apps/arr_client/lib/features/home/explore_data.dart`, `explore_chips.dart`, `explore_page.dart`; `apps/arr_client/test/features/home/explore_data_test.dart` (recorded `series.json` of 5.0.0.3041), `explore_test.dart`; `docs/decisions/2026-12-27-explore-your-library-by-genre-and-length.md` | #937 | Beyond Sonarr. Widget tests only; the release check **Explore your library by genre and by length** is unticked. |
| Recently added on Home, one poster per series | Nothing in Sonarr: the Recently added rail of Home shows one poster for each series imported in the last 14 days, newest import first, with a short caption of how many episodes were added ("+3", or "3+" when the read stopped at its limit of 5 pages of 50 records, so the count may be higher), and the full words ("3 episodes added, Yesterday") for a screen reader. A series imported episode by episode, or as a season pack, no longer fills the rail; a lone episode keeps its own title and its day and also opens the series; a film stays one poster. The poster opens the series page. The count never says watched or new to you, only added. A pick for the hero and for More picks is made from the same grouping, so one series is offered once. | Done | `apps/arr_client/lib/features/home/rails_data.dart` (`ImportGroup`, `recentlyAddedGroups`), `tonight_feed.dart`; `packages/core/lib/src/discovery/tonight_pick.dart`; `packages/servarr/lib/src/records/import_record.dart`; `packages/modules/sonarr/lib/src/adapters/overview.dart`; `apps/arr_client/test/features/home/recently_added_groups_test.dart`; `packages/core/test/discovery/tonight_pick_test.dart`; `packages/modules/sonarr/test/contract/imports_test.dart`; `docs/decisions/2026-12-27-recently-added-one-poster-per-series.md` | #913 | Beyond Sonarr. The page does not yet put the new episodes first; it opens as the series page always does. The release check **Recently added shows one poster per series** is unticked. |
| Missing shelf on the service page | A red "Missing" shelf after Downloading: up to 8 monitored episodes that have aired, newest first, each card with the series artwork (the placeholder while third-party artwork is off), series, SxEy, how long ago it aired, the word Missing with its icon, and a Search button that sends the existing episode search (one episode, as Wanted does, no confirmation for one); a header with the total and **See all missing** to Wanted; hidden while nothing is missing; a failed read shows Retry. One `wanted/missing` read per instance (the Wanted read, page 1), refreshed by the pull-down. | Done | `apps/arr_client/lib/features/home/dashboard/missing_block.dart`, `missing_shelf_data.dart`, `dashboard_logic.dart` (`missingShelf`); `apps/arr_client/test/features/home/missing_shelf_test.dart`; `docs/decisions/2026-12-16-sonarr-missing-shelf.md` | #713 | The shelf and the former Home tile counter (#678, removed in discovery-first slice 5) read `wanted/missing` separately (the tile reads one row for the count, the shelf one page for the cards). |
| Select mode: edit (monitored, profile, tags) | Select footer with count. | Done | `apps/arr_client/lib/features/library/manage/bulk_edit_sheet.dart`, `selection_bar.dart`; #323 (series type, season folders, monitor new seasons), #94 | #261 (closed) | Root folder is out of scope (owner decision: no file moving). |
| Season pass / update monitoring in bulk | Apply a monitoring option to selected series (old /seasonpass page). | Done | `library/manage/selection_actions.dart`, `bulk_series_sheets.dart`; #339 | #261 (closed) | One `POST seasonpass` with every selected id. |
| Mass editor: rename, delete, tags, root folder | Bulk organise and delete. | Done | `library/manage/bulk_dispatch.dart`, `bulk_series_sheets.dart`; #339 (rename, delete), #323 (tags) | #261 (closed) | Root folder change and file moving are out of scope (decision 2026-12-05, #261). Mixed selections: #295, #337 (closed). |
| Several services in one library | Not in Sonarr. | Done | `apps/arr_client/lib/features/library/library_controller.dart` | none | Beyond Sonarr; keep. |

### Add

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Search by name (lookup) | Debounced lookup with result cards. | Done | `apps/arr_client/lib/features/search/search_screen.dart` | none | |
| Lookup by tvdb:, imdb:, tmdb: | Id prefixes in the field. | Done | `search_screen.dart` (start text `searchStartSeriesIds` names the prefixes), `packages/modules/sonarr/lib/src/adapters/lookup.dart`; #293 | #276 (closed) | |
| Result card facts (year, network, seasons, genres, status, rating, plot, already-in-library) | Informs the pick. | Done | `search_tile.dart`, `search_facts.dart` (network, genres, status, rating, plot); already-in-library (#225); #293 | #276 (closed) | |
| State of a result already in the library | Not in Sonarr (its add dialog says "Already Exists" without a state). | Done | `apps/arr_client/lib/features/search/search_held.dart` (`heldStateProvider`), `search_tile.dart`, `search_screen.dart`; `apps/arr_client/test/features/search/search_held_test.dart`; `docs/decisions/2026-12-17-search-result-library-state.md` | #766 | A result a library service holds shows that item's state (Downloaded, Missing, Downloading, Unmonitored, Unreleased, Needs attention, Partly downloaded) as the shared state chip with icon and word, and for a series "34 of 40 episodes". The state is read from the saved library item of that service with no server request; a saved item older than a day, absent or unreadable says "State not read". Beyond Sonarr; keep. |
| Search results as a poster wall, filtered to what is not in the library | Not in Sonarr. | Done | `apps/arr_client/lib/features/search/search_wall.dart`, `search_standing.dart`, `search_filter_row.dart`, `search_layout.dart`, `search_screen.dart`; `packages/ui/lib/src/widgets/poster_card.dart`; `apps/arr_client/test/features/search/search_wall_test.dart`, `search_standing_test.dart`; `docs/decisions/2026-12-27-search-poster-wall-and-filter.md` | #936 | A button in the search app bar switches the results between the list and a wall of posters (the wall is the default from 600 dp; the choice is kept for the profile) with the title and year under each poster and the corner word and icon In library, Available, Partly available, Requested, Add or Request. Three chips above the results (All, Not in your library, In your library) carry the counts of the tab, and the tab count follows the filter; a filter that leaves nothing says "No titles match" with Show all. Read from the answers the search already has, no new request. The list is as before. Widget tests only; nothing on a phone or with TalkBack. The release check **Search results as a poster wall (#936)** is unticked. |
| Add form (root folder with free space, monitor, quality profile, series type, season folder, tags, search for missing) | Add dialog. | Done | `search/add/add_sheet.dart`, `add_form.dart`, `add_draft.dart` | none | Remembers the last choices. |
| Monitor new seasons, search for cutoff unmet | Two add options. | Done | `search/add/add_form.dart` (`addMonitorNewSeasons`, `addSearchCutoffUnmet`); #293 | #276 (closed) | |
| Import existing series (root folder scan) | Scan, match, add many. | Done | `apps/arr_client/lib/features/import_existing/`; #319 | #277 (closed) | Reads the unmapped folders of `GET rootfolder`; no folder browsing; the only place the app sends a path (decision 2026-12-05). |

### Series page

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Poster, title, monitor toggle, overview | Header: the fanart as a 16:9 backdrop under a dark scrim with the clearlogo (at most 60% of the width and 72 dp high) or, with no logo or artwork off, the title in the display style; one primary action under it chosen by state (Search automatically when episodes are missing, Downloading, Airs tonight at a time, Available, Unreleased as words with an icon; a state shown by the action is not repeated as a chip); then the poster beside the fact line; the monitor switch and interactive search stay below. | Done | `packages/ui/lib/src/widgets/title_header.dart`; `packages/modules/sonarr/lib/src/screens/series_header_parts.dart`, `series_detail.dart`; `packages/ui/test/widgets/title_header_test.dart`; `docs/decisions/2026-12-23-title-header.md`; #253 (artwork) | none | The search button is the existing automatic search of the series (no new write, no confirmation as before). Not run on a device. |
| Facts: runtime, rating, genres, network, certification, type, quality profile, tags, path, size | Header labels. | Done | `screens/series_detail.dart`, `series_facts.dart`; #306 | #263 (closed) | |
| Status chip (continuing, ended, upcoming, deleted), running years, original language | Header labels. | Done | `screens/series_facts.dart`, `series_header_parts.dart`; #306 | #263 (closed) | Icon and word, meaning on tap. |
| External links (TVDB, Trakt, TVmaze, IMDb, MDBList, TMDB) | Links popover. | Done | `screens/series_facts.dart` (`SeriesLinkSite`); #306 | #263 (closed) | Fixed hosts, numeric ids, no key in any link. |
| Alternate titles | Popover. | Done | `docs/wiki/The-Sonarr-page.md` (Alternate titles), `screens/series_header_parts.dart`; #306 | #263 (closed) | |
| Previous and next series arrows | Header. | Done | `screens/series_steps.dart`, `series_detail.dart`; #650 | #650 (open) | Previous series and Next series at the bottom of the page step through the saved library in sort-title order, replace the page and ask the server for nothing; they are left out at the ends and when no library is saved. |
| Refresh and scan | Toolbar. | Done | `screens/sonarr_actions.dart` (Refresh metadata, Rescan files) | none | |
| Search monitored (automatic search) | Toolbar. | Done | `screens/sonarr_actions.dart` | none | |
| Preview rename and rename | Toolbar and season menu. | Done | `screens/rename_page.dart`, `models/rename_preview.dart`; #324 | #267 (closed) | The server renames on its own naming settings; the app sends no path (decision 2026-12-05). |
| Manage episodes (files) | Edit files in bulk. | Done | `screens/files_screen.dart`, `files_controller.dart`, `file_edit_page.dart`, `adapters/files.dart`; #314 | #269 (closed) | Quality, language, release group, delete; no rename, no move, no path. |
| Series history | Modal with events and mark as failed. | Done | `screens/series_detail.dart`, `features/activity/history/item_history.dart`; #82, #223 | none | |
| Series monitoring options | Update monitoring modal. | Done | `adapters/monitor_options.dart`, `manage/edit_sheet.dart` | none | |
| Edit (monitored, monitor new seasons, season folder, series type, profile, path, tags) | Edit modal with move files prompt. | Done | `apps/arr_client/lib/features/library/manage/edit_sheet.dart`; #318 | #268 (closed) | The path is shown read-only and `moveFiles` is never sent: owner decision, no path editing and no file moving (decisions 2026-12-05, #268). |
| Delete (files, import exclusion) | Delete modal. | Done | `apps/arr_client/lib/features/library/manage/delete_dialog.dart`; #318 | #268 (closed) | Names the folder, the file count and the size. |
| Seasons list, newest first, Specials, progress label, size, season info | Accordion. | Done | `screens/season_card.dart`, `season_detail.dart`, `season_progress.dart`; #310, #333 | #264 (closed) | Season cards, as the UX direction and Sonarr's per-season progress agree (section 6). |
| Season monitor toggle | Per season. | Done | `screens/sonarr_actions.dart`, `season_card.dart`; #310 | none | |
| Season actions: search, interactive search, preview rename, manage files, history | Season menu. | Done | `screens/season_card.dart`, `rename_page.dart`, `files_screen.dart`; #310, #324, #314, #333 | #264, #267, #269 (closed) | Season history is wired to Show all (#312, closed). |
| Expand all / collapse all | Toolbar. | Done | `screens/season_expansion.dart`; #310 | #264 (closed) | |

### Episodes

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Row: monitor toggle, number (scene, absolute), title, air date | Table. | Done | `screens/episode_row.dart`, `packages/ui/lib/src/format/episode_numbering.dart`; #205, #317 | none | Anime and daily done (#205). |
| Row status: queue percent, grabbed, quality badge with cutoff, TBA, unmonitored, missing, not aired | EpisodeStatus. | Done | `screens/episode_row_look.dart`; #317 | #265 (closed) | Icon, word and state tone on each. |
| Finale, premiere and special markers | FinaleType. | Done | `screens/episode_row_look.dart` (`CalendarMarker`); #317, #300 | #265, #270 (closed) | The row and the calendar share one marker rule. |
| Optional columns (runtime, languages, codecs, release group, formats, score, size, path) | Table options. | Done | `screens/episode_columns.dart`; #317 | #265 (closed) | Kept per profile. |
| Episode screen: details, history, search tabs | Modal. | Done | `screens/episode_detail.dart` | none | |
| File card with media info, release group, scene name, formats, added date | Summary. | Done | `screens/episode_file_card.dart`, `file_details.dart`; #320 | #266 (closed) | A field the server does not send is left out (4.0.0.748 and 5.0.0.3041 recordings carry no `mediaInfo`). |
| Last searched on the episode page | A monitored episode that is Missing or below its cutoff says "Last searched 3 days ago" (the exact time on tap and in the spoken label) or "Never searched" in grey with an icon, using the relative date and 24 hour choices; nothing for any other episode. Only Sonarr 5 and later report "Never searched": an absent field is never read as never, so on 4.0.0.748 and 4.0.20.3014 nothing is shown unless the server sent a time. While the episode is read again or the read failed the line says "as last read" with the age of the data. No new request; season and episode rows are unchanged. | Done | `packages/ui/lib/src/widgets/last_searched_line.dart`; `packages/core/lib/src/models/episode.dart` `awaitsSearch`; `screens/episode_detail.dart`, `screens/sonarr_sources.dart` `reportsLastSearch`; `packages/ui/test/widgets/last_searched_line_test.dart`; `test/widget/episode_last_searched_test.dart`; `packages/core/test/models/awaits_search_test.dart` | #809 | Wanted rows share the same wording and logic. The release check **Last searched on the episode page** is unticked. |
| Airing line and next or previous episode | EpisodeAiring. | Done | `screens/episode_airing.dart`, `episode_detail.dart`; #320 | #266 (closed) | Previous and next stay inside the season. |
| Search an episode (automatic, interactive); delete file | Row and modal. | Done | `screens/sonarr_actions.dart` | none | |

### Calendar

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Month view | Grid with events. | Done | `apps/arr_client/lib/features/calendar/month_view.dart`, `month_grid.dart`; #252 | none | |
| Week view | Columns per day. | Done | `calendar/week_view.dart`, `week_grid.dart`; #252, #332 | none | TV guide grid; a collapsed cell opens the series (#301, closed); each row header carries the poster (#680). |
| Day, forecast and agenda views | List of days. | Done | `calendar/agenda_view.dart` | none | |
| Status colours and legend (downloaded, downloading, unmonitored, on air, missing, unaired) | Event colours and legend. | Done | `calendar/marker_state.dart` (`CalendarStatus.onAir`), `calendar_look.dart`; #300 | #270 (closed) | Six statuses in Sonarr's order (decision 2026-12-05). |
| Premiere, finale, special, cutoff-not-met markers | Icons. | Done | `calendar/calendar_tiles.dart`; #300 | #270 (closed) | |
| Options: show unmonitored, collapse episodes, show info, full colour, tag filter, first day, week header, time format | Options modal. | Done | `calendar/calendar_options_data.dart`, `calendar_sheets.dart` (unmonitored, collapse, information, premieres only, tags); #300. First day of the week and time format: `features/settings/display`, #331. | #270, #284 | Full colour is met: every calendar entry is filled with its state colour (`calendar_tiles.dart`). The week header date format is out of scope with the date-pattern decision (`docs/decisions/2026-12-15-sonarr-header-search-and-date-patterns-out-of-scope.md`); the app keeps the phone's own date format. |
| iCal feed link | Feed URL with API key. | Out of scope | Owner decision 2026-12-05 on #271: the app does not show or copy the iCal address, because it contains the API key. #271 closed as won't do. | #271 (closed) | |
| RSS sync, search for missing | Toolbar. | Done | `features/server_commands/`; #321; #262 | #262 | On the commands screen, from the library toolbar (series and movies), the calendar top bar and the service page. |
| Several services in one calendar | Not in Sonarr. | Done | `features/calendar/*` | none | Beyond Sonarr. |
| Search a missing episode from a calendar row | Search from the episode modal of the calendar. | Partial | `calendar/calendar_search.dart` (`ReleaseSearch`), `calendar_tiles.dart`, `week_grid.dart`; `apps/arr_client/test/features/calendar/calendar_search_test.dart`; `docs/decisions/2026-12-16-calendar-row-search.md` | #714 | A long press on a missing episode (agenda, month, Home Upcoming, week guide) opens Search and Interactive search, both are screen reader actions, and an accepted search reads the calendar again. A swipe towards the end of an agenda row searches the same way (decision `docs/decisions/2026-12-26-calendar-row-swipe-search.md`); the week and month views have no swipe because it changes the tab. Missing: a spoken "already queued" (the app does not read the queue before it sends), and a visible affordance beyond the spoken long press hint. |

### Activity

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Queue list: status icon, progress, time left, protocol, client | Table. | Done | `features/activity/queue/*` | none | |
| Queue actions: grab now, remove with choices, bulk remove | Select footer. | Done | `features/activity/queue/queue_actions.dart`, `remove_choices.dart` | none | |
| Queue filters, sort, columns, unknown-series option | Filter and options. | Done | `queue/queue_controls.dart`, `queue_view_controller.dart`; #299, #332 | #272 (closed) | Unknown-series switch in `docs/wiki/Queue-and-downloads.md`. |
| Queue badge on the menu (warnings, errors) | Sidebar badge. | Out of scope | Owner decision 2026-12-19, "all the alerts need to stop": no badge on the Activity entry (discovery-first slice 5, alert-inventory A1). The one attention rule `QueueEffect.needsAttention` (`packages/core/lib/src/models/queue_effect.dart`) stays and is counted by the Needs a look chip. `docs/decisions/2026-12-23-quiet-home-and-activity.md`: #299, #332, #342, #356 | #344 (closed) | Removed. The Needs a look chip counts the same rule. |
| Manual import (from queue and Missing) | Interactive import. | Done | `features/activity/manual_import/*` | none | |
| History list with event icons | Table. | Done | `features/activity/history/*` | none | #223. |
| History filters (event type, series, quality, language) | Filter menu. | Done | `history/history_controls.dart`, `history_filter_controller.dart`, `history_kinds.dart`; #308 | #273 (closed) | Asked of the server, so paging stays honest. |
| History event details | Details modal. | Done | `history/history_details.dart`, `history_event_tile.dart`; #308 | #273 (closed) | |
| Mark as failed | Row action. | Done | `activity/history/mark_failed.dart` | none | |
| Blocklist list, remove, bulk remove | Table. | Done | `activity/history/blocklist_screen.dart`, `blocklist_removal.dart`; `history_posters_test.dart` | none | Each row shows its series' poster from the embedded `series` (no extra request), also beside the checkbox in select mode; with third-party artwork off a placeholder shows (#767). |
| Blocklist filters, clear all | Filter. | Done | `blocklist_screen.dart` (select all, then remove), `history_controls.dart`; #308 | #273 (closed) | Clear all is select all of the filtered list, then remove. |

### Wanted

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Missing and Cutoff unmet lists, search selected, search all | Tables with confirmation. Each service header says "N episodes missing" or "N episodes below cutoff" (red with an error icon, or the partial colour with its icon, always with words) from the `totalRecords` of the page already read, "Showing 20 of 412" sits beside Show more and the button is read as "Show more of Name, 392 remain", each tab reads "Missing 412" (spoken "Missing, 412", the sum of the services, left out while any service has no count), and select mode says "N selected of M". | Done | `features/wanted/*`; `wanted_totals.dart`; `apps/arr_client/test/features/wanted/wanted_totals_test.dart` | #765 | No new kind of request: the total comes from the page the list already reads, for both tabs; a refresh, search or monitor change reloads both tabs (as many pages as each had loaded, at least one). The count follows the Monitored or Unmonitored filter in force. A server that sends no total gives no count, never 0. While a list is read again or after a failed read the saved number says "as last read" and the stale notice carries its age. Widget tests only; the release check **Wanted counts** is unticked. |
| Sort, last searched column, monitored filter, monitor or unmonitor selected | Table and toolbar. | Done | `wanted/wanted_query.dart` (`WantedSort.lastSearch`), `wanted_monitor.dart`; #292, #343 | #274 (closed) | A selection across services reports each service (#295, #337). |

### Interactive search

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Release list with filter, sort, rejection warning, grab | Table. | Done | `apps/arr_client/lib/features/library/releases/*`, `packages/ui/lib/src/releases/*` | none | |
| Seeders, peers, protocol, score, flags; season pack search; override match | Columns and modals. | Done | `releases/release_override.dart`, `release_filter_sheet.dart`, `release_toolbar.dart`; #304 | #275 (closed) | |

### Settings

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Media Management (naming, folders, import) | Configuration. | Out of scope | FR-019 | none | Configure on the server. |
| Profiles, Quality, Custom Formats | Configuration. | Out of scope | FR-019; names shown read-only in filters and edit | none | Names and scores are shown where used (releases, history). |
| Indexers, Download Clients, Connect, Metadata, Metadata Source | Configuration. | Out of scope | FR-019 | none | Health messages about them are shown (Home). |
| Import Lists | Configuration. | Done | Read-only list from `GET importlist`: `apps/arr_client/lib/features/import_lists/`; #340 | #311 (closed) | Creating, editing, testing and deleting lists are out of scope (FR-019). Sonarr has no endpoint for what a list holds, so there are no items to add from. |
| Tags | Create and delete tags. | Out of scope | tag names shown read-only (`ServerOption`) | none | Assigning tags is in scope and done. |
| General (host, security, proxy, logging, updates, backups) | Configuration. | Out of scope | FR-019 | none | |
| UI (first day of week, date formats, time format, relative dates, colour-impaired, theme, language) | Display preferences. | Out of scope | `apps/arr_client/lib/features/settings/display`, `settings/theme`; #331, #343 (relative dates, 12 or 24 hour time, first day of the week; theme with true black and dynamic colour) | #284 (closed), #335 (closed) | The short and long date patterns and the server time zone display are out of scope: owner decision 2026-12-15, the app keeps the phone's own date format (`docs/decisions/2026-12-15-sonarr-header-search-and-date-patterns-out-of-scope.md`). Colour-impaired mode is covered by icon plus word; language follows the system. |
| Root folders (free space, unmapped) | Under Media Management. | Done | `apps/arr_client/lib/features/status/roots_block.dart`; #313 | #282 (closed) | Read-only; also free space in the add sheet. |

### System

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Status: about, health, disk space, more info | Status page. | Done | `apps/arr_client/lib/features/status/status_screen.dart`, `about_block.dart`, `health_block.dart`, `disk_block.dart`; #313 | #282 (closed) | Read-only, with Sonarr's disk limits (80% and 90%). |
| Tasks (scheduled, queued) | Tasks page. | Done | `features/status/tasks_screen.dart`, `tasks_block.dart`; #316 | #283 (closed) | Read-only. |
| Updates | List of versions and changes. | Done | `features/status/updates_screen.dart`; #316 | #283 (closed) | Read-only; applying updates is out of scope and refused by the allow-list. |
| Events (log table) | Warnings and errors. | Done | `features/status/events_screen.dart`, `events_controller.dart`; #316 | #283 (closed) | Read-only; 50 a page, stops at 500. |
| Backup (create, restore, delete) | Server backups. | Out of scope | Server administration; restore overwrites configuration; `system/backup` is refused by the allow-list (decision 2026-12-05, #283) | none | |
| Log files and update log files | Download logs. | Out of scope | Server administration; `log/file` is refused by the allow-list (decision 2026-12-05, #283) | none | |

### Statistics (v5)

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Statistics page: totals and composition charts | Doughnut and bar charts by status, type, episode state, profile, quality, tag. | Done | `apps/arr_client/lib/features/statistics/*`; #307 | #279 (closed) | Computed on the phone; size by file quality is not drawn (it needs one `episodefile` read per series); charts have a sentence and a table. |
| Statistics: Most missing | Not in Sonarr. | Done | `apps/arr_client/lib/features/statistics/series_missing_card.dart`, `statistics_logic.dart` (`missingEpisodesOf`); #807 | #807 | A card of the ten monitored series with the most missing episodes (monitored, aired, no file: the rule of the Missing total), biggest gap first, ties by title; poster, "N episodes missing" in the Missing tone with its icon, a bar; a row opens the series. A line counts the other series and the missing episodes of unmonitored series. Computed from the saved library, no new request; a saved or refreshed-with-failure library says its age; no card when nothing is missing or the library was not read. |

### UX

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Dashboard: now and next, new for you, the week | Not in Sonarr. | Done | `apps/arr_client/lib/features/home/dashboard/*`; #298 | #278 (closed) | Follow-ups: #303 (closed): a two-instance widget test, a tighter read count, the colour of the middle segment of the week bar. |
| New-episode markers and caught-up | Not in Sonarr. | Done | `packages/modules/sonarr/lib/src/screens/seen_series.dart`; #297 | #280 (closed) | Local `seen_series` table (decision 2026-12-05). |
| Discovery: Missed it, new and upcoming, because you have | Not in Sonarr. | Done | `apps/arr_client/lib/features/discover/*` (`discover_facets.dart`); #309, #340 (Request on a Discover card, Seerr shelves only with a Seerr; without one the tab shows rails from the Sonarr library and an invitation to add Seerr, #898), #402 (genre and network chips) | #281 (closed), #311 (closed) | The genre and network chips read Seerr's genre and discover lists, with fixtures of the three pinned Seerr versions. Each shelf is a PosterRail of PosterCards with Request and Add under the poster (discovery-first #862) and shows the vote average with a star where Seerr has one (#863); the release checks are unticked. |
| More like this rail on the series page | Not in Sonarr. | Done | `apps/arr_client/lib/app/slots/more_like_this_slot.dart`; `apps/arr_client/test/app/slots/more_like_this_slot_test.dart`; `docs/decisions/2026-12-26-more-like-this-rail-on-title-pages.md`; the slot is placed by `packages/modules/sonarr/lib/src/screens/series_detail.dart` | #894 | With a Seerr in the profile the page ends with a poster rail of the titles Seerr lists as similar: a held title wears its library state (icon and word) and opens the library page, a requested one wears Requested, others open the Seerr title page. Read only when the end of the page is near; only the TMDB id is sent, to your own Seerr; no Seerr shows nothing; a failed read leaves a quiet Try again. Widget tests only; the release check **More like this rail on series and movie pages** is unticked. |
| Cast and Trailer button on the series page | Not in Sonarr: its series page has no cast and no trailer. | Done | `apps/arr_client/lib/app/slots/cast_and_trailer_slot.dart`, `cast_and_trailer_data.dart`; `packages/core/lib/src/module/capabilities/title_cast.dart`; `packages/modules/seerr/lib/src/adapters/discovery.dart` (`castAndTrailer`); `apps/arr_client/test/app/slots/cast_and_trailer_slot_test.dart`; `packages/modules/seerr/test/contract/cast_and_trailer_test.dart`; `docs/decisions/2026-12-27-series-page-cast-and-trailer-from-seerr.md`; the slot is placed after the overview by `packages/modules/sonarr/lib/src/screens/series_detail.dart` | #934 | With a Seerr in the profile and a TMDB id on the series, the page shows a Trailer button (when Seerr lists a YouTube trailer; it opens outside the app at once) and a round photo Cast rail of the first 12 members as Seerr lists them (name and character, initials without a photo, a tap opens the Seerr person page). The cast is labelled as Seerr's, from TMDB. No Seerr, no TMDB id, a failed read or nothing to show draws nothing, with no message; a failed refresh keeps the rail with "Read at". One Seerr detail read feeds both. The Radarr half of the story is left for the Radarr round. Widget and contract tests only; the release check **Series page cast and Trailer button from Seerr** is unticked. |
| Keyboard shortcuts | Page shortcuts. | Out of scope | No keyboard on a phone | none | Touch equivalents: next row. |
| Touch equivalents of hover and shortcut actions (swipe, long press) | Hover buttons. | Done | `packages/ui/lib/src/widgets/row_actions.dart`, `screens/episode_row.dart`; #328 | #285 (closed) | Swipe on episode rows of a season, screen reader actions on episode and wanted rows, long press selects in the library and Wanted. |
| Notifications and health messages | Toasts, sidebar badges, health list. | Done | `features/settings/notifications/*`, `features/home/health_section.dart`, `app/health_wording.dart` | none | Push-style notifications through the background check (#134). |
| Theme, dark and light | Theme setting. | Done | `features/settings/theme/*` | none | Dark is the default for a new install and for a phone that never stored a theme, whatever the phone is set to; Follow system, Light, Dark and True black stay in Settings (see `docs/decisions/2026-12-23-dark-by-default.md`). A light and dark pass of every screen on a device is T168 and is not done (section 9). |
| Colour semantics: red missing, purple downloading, green complete, orange warning | Colours. | Done | #250 (`packages/ui/lib/src/theme/item_state_colors.dart`), #300 (on air), #340 (Continuing and Ended words), #355 (`service_status_colors.dart`) | #255 (closed) | `ServiceStatusColors` is a view over `ItemStateColors`: one palette. See section 5. |

## 4. Backlog status

Order is what the owner values: daily screens first. Priority 1 was next, 4 was last. Every story carried the same acceptance block for accessibility (48 dp, spoken labels, 200% text at 320 dp, light, dark and true black, no colour-only state) and the same definition of done (tests including contract fixtures for Sonarr 4.0.0.748, 4.0.20.3014 and 5.0.0.3041, a fresh QA run, docs).

| Order | Issue | Priority | Issue state | Pull request | Title |
|---|---|---|---|---|---|
| 1 | #256 | P1 | Closed | #305 | Library sort and quick filters follow Sonarr |
| 2 | #257 | P1 | Closed | #326, #340 | Library progress, state legend and summary |
| 3 | #263 | P1 | Closed | #306 | Series page shows the same facts as Sonarr's header |
| 4 | #264 | P1 | Closed | #310, #333 | Series page seasons: progress, season actions, expand all |
| 5 | #265 | P1 | Closed | #317 | Episode rows: status, quality, finale and premiere markers |
| 6 | #270 | P1 | Closed | #300 | Calendar status colours, legend, markers and options |
| 7 | #274 | P1 | Closed | #292 | Wanted: sort, last searched, monitored filter, monitor selected |
| 8 | #276 | P1 | Closed | #293 | Add a series: richer results, id lookup, every add option |
| 9 | #278 | P1 | Closed | #298 | Sonarr dashboard |
| 10 | #258 | P2 | Closed | #315 | Library overview view and view options |
| 11 | #259 | P2 | Closed | #330, #390, release groups | Library filters on network, genre, type, language and more |
| 12 | #261 | P2 | Closed | #323, #339 | Selected series: season pass, rename, delete, bulk edits |
| 13 | #266 | P2 | Closed | #320 | Episode page: file, media info, airing line |
| 14 | #267 | P2 | Closed | #324 | Rename: preview and rename episode files |
| 15 | #272 | P2 | Closed | #299, #332, #342 | Queue: filters, sort, badge, columns |
| 16 | #273 | P2 | Closed | #308 | History and blocklist filters and details |
| 17 | #275 | P2 | Closed | #304 | Interactive search: flags, season pack, override |
| 18 | #279 | P2 | Closed | #307 | Statistics |
| 19 | #280 | P2 | Closed | #297 | New episode markers and caught up |
| 20 | #260 | P3 | Closed | #329 | Library fast scroll with a letter bubble |
| 21 | #262 | P3 | Closed | #321 | Update library, RSS sync, search all missing |
| 22 | #268 | P3 | Closed | #318 | Edit a series (no path editing) and delete with the same choices |
| 23 | #281 | P3 | Closed | #309, #340 | Discovery shelves for Sonarr users |
| 24 | #282 | P3 | Closed | #313 | Service status page |
| 25 | #269 | P4 | Closed | #314 | Manage episode files |
| 26 | #271 | P4 | Closed (won't do) | none | Calendar feed address: the owner said no |
| 27 | #277 | P4 | Closed | #319 | Import existing series from a root folder |
| 28 | #283 | P4 | Closed | #316 | Read-only System pages: tasks, updates, events |
| 29 | #284 | P4 | Closed | #331, #343 | Display preferences |
| 30 | #285 | P4 | Closed | #328 | Quick actions on rows: swipe and long press |

30 stories. A story issue left open after a merged pull request means the pull request did not close it (it used `Refs`), or the story names something left; it does not by itself mean the work is missing. No other issue that touches this audit is open (#337, #295, #303 and #286 are closed).

## 5. Colour and icon semantics

| Meaning | Sonarr (frontend source) | The app (UX direction and #250) | Difference |
|---|---|---|---|
| Series complete, continuing | primary (blue) bar | Downloaded (green) | A Continuing line with icon and word on every series tile (#340, #327). |
| Series complete, ended | success (green) bar | Downloaded (green) | An Ended line (#340, #306). |
| Missing and monitored | danger (red) | Missing (red) | Same. |
| Missing and unmonitored | warning (orange) | Not monitored (grey) | Deliberate: grey says 'ignored', amber is kept for 'something I started is stuck'. |
| Downloading | purple | Downloading (purple) | Same. |
| Queue import pending or blocked | purple or orange | Needs attention (amber) | Same in meaning; a stalled client download is amber too (#342). |
| Calendar: on air now | a state with its own colour | On air (#300) | Done. |
| Episode: TBA, not aired, unmonitored, missing | clock, calendar, bookmark and warning icons | Unreleased and Not monitored states | Icons per state plus words (#317). |
| Colour-impaired mode | a global switch | not needed | Every state carries an icon and a word. |

## 6. Conflicts and corrections

No open issue conflicts with Sonarr's behaviour. Conflicts were with the merged UX direction (`docs/design/sonarr-ux-direction.md`, #249); how each was settled:

1. Series page: the UX direction replaced the season accordion with season cards; Sonarr's season-level actions (search, interactive search, preview rename, manage files, history) and the progress label stay on the season (#310, #324, #314). Settled.
2. Stats: the UX direction's Stats screen shows downloaded against aired per day; Sonarr 5's Statistics page is library composition. Both are in the one screen (#307). Settled.
3. Colours: one Downloaded green; Continuing and Ended are words (#340, decision 2026-12-05). Settled.
4. Issue #234 (error banner stays until Retry) is consistent with Sonarr, whose frontend refetches on reconnect; a comment with the reference was added. Issue #234 is closed.
5. #255 (reconcile service and item state colours) is done in #355: `ServiceStatusColors` reads `ItemStateColors`.

## 7. Decisions of the owner

- #271 the iCal feed address contains the API key: no, the app does not show or copy it (2026-12-05, issue closed as won't do).
- #277 import existing series: in, built (#319).
- #268 typing a series path on the phone: no path editing and no file moving anywhere (decisions 2026-12-05, #261, #268); the path is shown read-only.
- Sonarr's Table view: not offered on phones (decision 2026-12-05, #258).

## 8. Sonarr source references

`frontend/src/` of tag v4.0.20.3014: `Series/Index`, `Series/Details`, `Episode`, `EpisodeFile`, `Calendar`, `Activity`, `Wanted`, `InteractiveSearch`, `AddSeries`, `Store/Actions` (columns, filters and sort keys are defined in the actions files), `System`, `Settings`. `develop`: `Statistics`, `InteractiveSearch/InteractiveSearchCard.tsx`, `Calendar/Events/getCalendarStatusLabel.ts`.

## 9. Verification: what is not verified

- This update is a reading of the source on `main`, of the merged pull requests and of the issues. No test was run for it and the app was not started.
- Nothing in the Done rows was run on a device. The Sonarr checks on an emulator (rounds 1 to 7 of `docs/release-checks.md`, build 66ca825 and earlier) ran before most of the stories above were built; the stories #256 to #285 were verified by widget and contract tests and by QA of each pull request, not by a round on a phone or an emulator.
- Contract fixtures exist for Sonarr 4.0.0.748, 4.0.20.3014 and 5.0.0.3041 only. No other Sonarr version was read, and the minimum version of the app is 4.0.
- A fixture that a server does not send (for example `mediaInfo` on 4.0.0.748 and 5.0.0.3041) is handled by leaving the field out; whether the real server of a given install sends it was not checked.
- No TalkBack pass was made on the new screens, and the accessibility checks are widget tests at 200% text and 320 dp, not a device. T168, the light and dark pass of every screen on a device, is not done.
- Discovery depends on a Seerr; its shelves were read against the pinned Seerr fixtures, not a live Seerr.
- Radarr, Lidarr, Readarr and the other services were not part of this update.
