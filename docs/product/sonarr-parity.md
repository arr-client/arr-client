# Sonarr parity: what Sonarr does, what the app does, what is left

Status: product owner reading of Sonarr's frontend source, 2026-12-05. Nothing was run: Sonarr was not started, and the source was read as data only.

## 1. How this was made

- Source read: Sonarr release tag `v4.0.20.3014` (the latest Sonarr release tag, `frontend/src`, React with Redux) and the `develop` branch (v5, a TypeScript and React Query rewrite of the same screens; it adds the Statistics page, card layouts for small screens and text labels for calendar states). Note: the Sonarr repository also carries tags `v5.*` and `v6.*` that are Radarr releases; they were not used.
- Pages read: library index (posters, overview, table, sort, filter, options, select mode), add new and import, series details with seasons and episodes, episode modal, calendar with legend, options and iCal, activity (queue, history, blocklist), wanted, interactive search, manual import, settings (all pages, to classify), system (all pages), statistics (develop).
- Our side read: `apps/arr_client`, `packages/modules/sonarr`, `packages/servarr`, `packages/ui`, `docs/design/sonarr-ux-direction.md`, specs (`specs/001-arr-companion-app`, FR-019 and the out-of-scope list), all issues and pull requests (to #255).
- Rule for scope: the app is for using the services (constitution principle I, FR-019). A Sonarr page that creates or edits server configuration is out of scope; a read-only view of it is in scope only when it helps daily use.

## 2. Summary

| Status | Rows |
|---|---|
| Done | 26 |
| Partly | 24 |
| Missing | 32 |
| Out of scope | 9 |
| Total | 91 |

In flight (open pull requests, not counted as Done): #250 state colours, #251 Home service picker and service page, #252 calendar month and week, #253 episode thumbnails and artwork, #248 library list freshness, #240 Radarr parity. The stories below do not repeat them; they add what Sonarr has that those pull requests leave out, and each says which of them it depends on.

## 3. Feature by feature

Refs are repository paths or pull requests. `Story` is the GitHub issue.


### Library

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Posters view | Grid of posters with title, monitored icon, quality profile, a progress bar (files over episodes, coloured by state) and one fact of the current sort. | Partly | `apps/arr_client/lib/features/library/library_view_body.dart` (grid), `library_tiles.dart`; no progress bar, no sort fact | #256, #257 |  |
| Overview view | Poster beside the plot and info rows (network, profile, previous airing, added, seasons, path, size). | Missing | none | #258 |  |
| Table view with column picker | Selectable columns (banner, network, next airing, ... 25 columns). | Out of scope | Desktop pattern. Phones use the list; wide layouts use list and detail panes (#159). | none | Out of scope as a column table; its columns are reachable as sort keys, filters and options in the stories. |
| Sort menu (monitored status, title, network, language, profile, next airing, previous airing, added, seasons, episode progress, episode count, latest season, path, size, tags, rating) | Sort with direction, ties on title; empty values last. | Partly | `apps/arr_client/lib/features/library/library_query.dart` (title, added, year, size only) | #256 |  |
| Quick filters (All, Monitored, Unmonitored, Continuing, Ended, Missing episodes) | One tap filter menu. | Partly | `apps/arr_client/lib/features/library/library_filter_sheet.dart` (state, monitored, profile, tags; no Continuing/Ended) | #256 |  |
| Custom filters / filter builder | Any field, any operator, saved with a name. | Missing | none | #259 | Phones get field chips and saved filters, not an operator builder. |
| View options (poster size, show title, monitored, profile, tags, search action, detailed progress) | Per view, remembered. | Missing | none | #258 |  |
| Jump bar | Letter or group bar beside the list. | Missing | none | #260 |  |
| Legend and library summary footer | Colour legend, series, ended, continuing, monitored, unmonitored, episodes, files, total size. | Missing | none | #257 |  |
| Header search | Fuzzy search over title, alternate titles and ids from every page. | Partly | `apps/arr_client/lib/features/library/library_toolbar.dart` (title filter); Search screen is for adding | #259 |  |
| Update all, RSS sync | Toolbar commands. | Missing | none | #262 |  |
| Select mode: edit (monitored, profile, tags) | Select footer with count. | Partly | `apps/arr_client/lib/features/library/manage/bulk_edit_sheet.dart`, `selection_bar.dart` | #261 | Series type, season folders, monitor new seasons and root folder are missing. |
| Season pass / update monitoring in bulk | Apply a monitoring option to selected series (old /seasonpass page). | Missing | single series only: `apps/arr_client/lib/features/library/manage/edit_sheet.dart` (editApplyMonitorOption) | #261 |  |
| Mass editor: rename, delete, tags, root folder | Bulk organise and delete. | Missing | bulk search and tags exist; no rename, no bulk delete | #261 |  |
| Several services in one library | Not in Sonarr. | Done | `apps/arr_client/lib/features/library/library_controller.dart` | none | Beyond Sonarr; keep. |

### Add

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Search by name (lookup) | Debounced lookup with result cards. | Done | `apps/arr_client/lib/features/search/search_screen.dart` | none |  |
| Lookup by tvdb:, imdb:, tmdb: | Id prefixes in the field. | Partly | `packages/modules/sonarr/lib/src/adapters/lookup.dart` uses `tvdb:` internally, the field does not advertise it | #276 |  |
| Result card facts (year, network, seasons, genres, status, rating, plot, already-in-library) | Informs the pick. | Partly | `search_tile.dart` (title, year, state); already-in-library done (#225) | #276 |  |
| Add form (root folder with free space, monitor, quality profile, series type, season folder, tags, search for missing) | Add dialog. | Done | `search/add/add_sheet.dart`, `add_draft.dart` | none | Remembers the last choices. |
| Monitor new seasons, search for cutoff unmet | Two add options. | Missing | none | #276 |  |
| Import existing series (root folder scan) | Scan, match, add many. | Missing | none | #277 | Low priority. |

### Series page

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Poster, title, monitor toggle, overview | Header. | Done | `packages/modules/sonarr/lib/src/screens/series_detail.dart` | none | Artwork restyle in #253. |
| Facts: runtime, rating, genres, network, certification, type, quality profile, tags, path, size | Header labels. | Done | `packages/modules/sonarr/lib/src/screens/series_detail.dart` | none |  |
| Status chip (continuing, ended, upcoming, deleted), running years, original language | Header labels. | Partly | status text only in the facts line | #263 |  |
| External links (TVDB, Trakt, TVmaze, IMDb, MDBList, TMDB) | Links popover. | Missing | none (the app has a link opener on Home: `features/home/open_link.dart`) | #263 |  |
| Alternate titles | Popover. | Missing | none | #263 |  |
| Previous and next series arrows | Header. | Missing | none | #263 |  |
| Refresh and scan | Toolbar. | Done | `packages/modules/sonarr/lib/src/screens/sonarr_actions.dart` (Refresh metadata, Rescan files) | none |  |
| Search monitored (automatic search) | Toolbar. | Done | `packages/modules/sonarr/lib/src/screens/sonarr_actions.dart` | none |  |
| Preview rename and rename | Toolbar and season menu. | Missing | none | #267 |  |
| Manage episodes (files) | Edit files in bulk. | Missing | none | #269 | Low priority. |
| Series history | Modal with events and mark as failed. | Done | `packages/modules/sonarr/lib/src/screens/series_detail.dart` (HistorySection), `features/activity/history/item_history.dart` | none | #82, #223. |
| Series monitoring options | Update monitoring modal. | Done | `packages/modules/sonarr/lib/src/adapters/monitor_options.dart`, `manage/edit_sheet.dart` | none |  |
| Edit (monitored, monitor new seasons, season folder, series type, profile, path, tags) | Edit modal with move files prompt. | Partly | `apps/arr_client/lib/features/library/manage/edit_sheet.dart` (monitored, profile, tags) | #268 |  |
| Delete (files, import exclusion) | Delete modal. | Done | `apps/arr_client/lib/features/library/manage/delete_dialog.dart` | none |  |
| Seasons list, newest first, Specials, progress label, size, season info | Accordion. | Partly | `packages/modules/sonarr/lib/src/screens/season_detail.dart`, `season_progress.dart` | #264 | Conflict with the chip navigation of the UX direction: see section 6. |
| Season monitor toggle | Per season. | Done | `packages/modules/sonarr/lib/src/screens/sonarr_actions.dart` | none |  |
| Season actions: search, interactive search, preview rename, manage files, history | Season menu. | Partly | search and interactive search exist; no rename, files, season history | #264, #267, #269 |  |
| Expand all / collapse all | Toolbar. | Missing | none | #264 |  |

### Episodes

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Row: monitor toggle, number (scene, absolute), title, air date | Table. | Done | `packages/modules/sonarr/lib/src/screens/season_detail.dart`, `ui/format/episode_numbering.dart` | none | Anime and daily done (#205). |
| Row status: queue percent, grabbed, quality badge with cutoff, TBA, unmonitored, missing, not aired | EpisodeStatus. | Partly | state colours in #250; no quality badge on rows, no TBA, no cutoff marker | #265 |  |
| Finale, premiere and special markers | FinaleType. | Missing | none | #265, #270 |  |
| Optional columns (runtime, languages, codecs, release group, formats, score, size, path) | Table options. | Missing | none | #265 |  |
| Episode screen: details, history, search tabs | Modal. | Done | `packages/modules/sonarr/lib/src/screens/episode_detail.dart` | none |  |
| File card with media info, release group, scene name, formats, added date | Summary. | Partly | `packages/modules/sonarr/lib/src/screens/episode_detail.dart` (quality, size, languages, video, audio) | #266 |  |
| Airing line and next or previous episode | EpisodeAiring. | Partly | air date only | #266 |  |
| Search an episode (automatic, interactive); delete file | Row and modal. | Done | `packages/modules/sonarr/lib/src/screens/sonarr_actions.dart` | none |  |

### Calendar

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Month view | Grid with events. | Partly | #252 (open) | none | In flight: month grid with markers and stats. |
| Week view | Columns per day. | Partly | #252 (open): TV guide grid | none | In flight. |
| Day, forecast and agenda views | List of days. | Done | `apps/arr_client/lib/features/calendar/agenda_view.dart` | none | Agenda covers day and forecast; selection of a day exists. |
| Status colours and legend (downloaded, downloading, unmonitored, on air, missing, unaired) | Event colours and legend. | Partly | #250 colours; no on-air state, no legend | #270 |  |
| Premiere, finale, special, cutoff-not-met markers | Icons. | Missing | none | #270 |  |
| Options: show unmonitored, collapse episodes, show info, full colour, tag filter, first day, week header, time format | Options modal. | Missing | services filter only | #270, #284 |  |
| iCal feed link | Feed URL with API key. | Missing | none | #271 | Owner decision needed on the key in the URL. |
| RSS sync, search for missing | Toolbar. | Missing | none | #262 |  |
| Several services in one calendar | Not in Sonarr. | Done | `features/calendar/*` | none | Beyond Sonarr. |

### Activity

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Queue list: status icon, progress, time left, protocol, client | Table. | Done | `features/activity/queue/*` | none |  |
| Queue actions: grab now, remove with choices, bulk remove | Select footer. | Done | `features/activity/queue/queue_actions.dart`, `remove_choices.dart` | none |  |
| Queue filters, sort, columns, unknown-series option | Filter and options. | Missing | none | #272 |  |
| Queue badge on the menu (warnings, errors) | Sidebar badge. | Partly | Home shows active downloads | #272 |  |
| Manual import (from queue and Missing) | Interactive import. | Done | `features/activity/manual_import/*` | none |  |
| History list with event icons | Table. | Done | `features/activity/history/*` | none | #223. |
| History filters (event type, series, quality, language) | Filter menu. | Missing | none | #273 |  |
| History event details | Details modal. | Partly | `history_event_tile.dart` shows message, reason, indexer, client, group | #273 |  |
| Mark as failed | Row action. | Done | `activity/history/mark_failed.dart` | none |  |
| Blocklist list, remove, bulk remove | Table. | Done | `activity/history/blocklist_screen.dart`, `blocklist_removal.dart` | none |  |
| Blocklist filters, clear all | Filter. | Missing | none | #273 | Clear all is a bulk remove of the filtered list. |

### Wanted

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Missing and Cutoff unmet lists, search selected, search all | Tables with confirmation. | Done | `features/wanted/*` | none |  |
| Sort, last searched column, monitored filter, monitor or unmonitor selected | Table and toolbar. | Missing | none | #274 |  |

### Interactive search

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Release list with filter, sort, rejection warning, grab | Table. | Done | `apps/arr_client/lib/features/library/releases/*`, `packages/ui/lib/src/releases/*` | none |  |
| Seeders, peers, protocol, score, flags; season pack search; override match | Columns and modals. | Partly | indexer and quality filters done; the rest missing | #275 |  |

### Settings

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Media Management (naming, folders, import) | Configuration. | Out of scope | FR-019 | none | Configure on the server. |
| Profiles, Quality, Custom Formats | Configuration. | Out of scope | FR-019; names shown read-only in filters and edit | none | Names and scores are shown where used (releases, history). |
| Indexers, Download Clients, Import Lists, Connect, Metadata, Metadata Source | Configuration. | Out of scope | FR-019 | none | Health messages about them are shown (Home). Import lists: read-only view in discovery story. |
| Tags | Create and delete tags. | Out of scope | tag names shown read-only (`ServerOption`) | none | Assigning tags is in scope and done. |
| General (host, security, proxy, logging, updates, backups) | Configuration. | Out of scope | FR-019 | none |  |
| UI (first day of week, date formats, time format, relative dates, colour-impaired, theme, language) | Display preferences. | Partly | theme with true black and dynamic colour (`features/settings/theme`); dates follow the system locale | #284 | Colour-impaired mode is covered by icon plus word; language follows the system. |
| Root folders (free space, unmapped) | Under Media Management. | Partly | free space shown in the add sheet | #282 | Read-only. |

### System

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Status: about, health, disk space, more info | Status page. | Partly | health and disk space on Home (`features/home/*`) | #282 |  |
| Tasks (scheduled, queued) | Tasks page. | Missing | none | #283 | Read-only. |
| Updates | List of versions and changes. | Missing | only the health message 'A new update is available' | #283 | Read-only; applying updates is out of scope. |
| Events (log table) | Warnings and errors. | Missing | none (the app has its own diagnostic log) | #283 | Read-only. |
| Backup (create, restore, delete) | Server backups. | Out of scope | Server administration; restore overwrites configuration | none |  |
| Log files and update log files | Download logs. | Out of scope | Server administration | none |  |

### Statistics (v5)

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Statistics page: totals and composition charts | Doughnut and bar charts by status, type, episode state, profile, quality, tag. | Missing | none | #279 | Only in Sonarr develop (v5). |

### UX

| Sonarr page or feature | What Sonarr does | Status | Our refs | Story | Note |
|---|---|---|---|---|---|
| Dashboard, 'now and next', caught-up markers, discovery | Not in Sonarr. | Missing | UX direction slices 4, 6, 7, 8 | #278, #279, #280, #281 |  |
| Keyboard shortcuts | Page shortcuts. | Out of scope | No keyboard on a phone | none | Touch equivalents: story below. |
| Touch equivalents of hover and shortcut actions (swipe, long press) | Hover buttons. | Missing | long press selects in the library only | #285 |  |
| Notifications and health messages | Toasts, sidebar badges, health list. | Done | `features/settings/notifications/*`, `features/home/health_section.dart`, `app/health_wording.dart` | none | Push-style notifications through the background check (#134). |
| Theme, dark and light | Theme setting. | Done | `features/settings/theme/*` | none |  |
| Colour semantics: red missing, purple downloading, green complete, orange warning | Colours. | Partly | #250 (open) | #257, #270 | See section 5. |

## 4. Prioritised backlog

Order is what the owner values: daily screens first (library, series page, episode rows, calendar, activity, wanted, search and add, then the guide-style screens), then settings-lite and system. Priority 1 is next, 4 is last. Every story carries the same acceptance block for accessibility (48 dp, spoken labels, 200% text at 320 dp, light, dark and true black, no colour-only state) and the same definition of done (tests including contract fixtures for Sonarr 4.0.0.748, 4.0.20.3014 and 5.0.0.3041, a fresh QA run, docs).

| Order | Issue | Size | Priority | Title | Depends on |
|---|---|---|---|---|---|
| 1 | #256 | M | P1 | Library sort and quick filters follow Sonarr (next airing, status, missing) | None (the state colours of #250 and the artwork of #253 are independent) |
| 2 | #257 | M | P1 | Library shows episode progress, a state legend and a summary of the library | Uses the state tokens of #250 |
| 3 | #263 | M | P1 | Series page shows the same facts as Sonarr's header (status, years, links, alternate titles) | Visual restyle (hero, fanart, clearlogo) belongs to #253 and the design doc section 2 |
| 4 | #264 | L | P1 | Series page seasons follow Sonarr: progress per season, season actions, expand all | Depends on: Series page shows the same facts; Interactive search parity for the season pack |
| 5 | #265 | M | P1 | Episode rows show status, quality, finale and premiere markers like Sonarr | Related: #253 (thumbnails), #250 (colours) |
| 6 | #270 | M | P1 | Calendar shows Sonarr's status colours and legend, its markers and its options | Depends on: #252 (month, week and agenda views), #250 (state tokens) |
| 7 | #274 | M | P1 | Wanted: sort, last searched, monitored filter and monitor selected, like Sonarr | None |
| 8 | #276 | M | P1 | Add a series: richer results, id lookup and every add option Sonarr has | None |
| 9 | #278 | L | P1 | Sonarr dashboard: now and next, new for you, week stats (design slice 4) | Depends on: #251, #253, Calendar shows Sonarr's status colours |
| 10 | #258 | M | P2 | Library overview view and view options (poster size, what each tile shows) | Depends on: Library sort and quick filters follow Sonarr; Library shows episode progress |
| 11 | #259 | M | P2 | Library filters on network, genre, type, language and more; search by alternate title and id | Depends on: Library sort and quick filters follow Sonarr |
| 12 | #261 | M | P2 | Selected series: season pass, rename, delete and the other bulk edits | None |
| 13 | #266 | M | P2 | Episode page shows the file, media info, history and the airing line as Sonarr does | Depends on: Episode rows show status and quality (shared records) |
| 14 | #267 | M | P2 | Rename: preview and rename episode files | Bulk rename of selected series is in the bulk-actions story |
| 15 | #272 | M | P2 | Queue: filters, sort, status badge and the missing columns of Sonarr's queue | Not duplicated by #250 (colours only) |
| 16 | #273 | M | P2 | History and blocklist: filters by event type, series, quality and language, with detail view | None |
| 17 | #275 | M | P2 | Interactive search shows seeders, peers, score, flags and protocol, and can override a rejection | Used by: Series page seasons follow Sonarr (season-level search) |
| 18 | #279 | L | P2 | Statistics: library composition as in Sonarr 5 and activity over time (design slice 6) | Depends on: Sonarr dashboard |
| 19 | #280 | L | P2 | New episode markers and 'caught up' (design slice 7) | Depends on: Sonarr dashboard; Library sort and quick filters follow Sonarr |
| 20 | #260 | S | P3 | Library fast scroll with a letter bubble | Depends on: Library sort and quick filters follow Sonarr |
| 21 | #262 | S | P3 | Update library, RSS sync and search all missing from the library and calendar | None |
| 22 | #268 | M | P3 | Edit a series with the same fields as Sonarr, and delete one with the same choices | The path is a server filesystem path: show it, allow typing, no browse (browsing the server's disks is configuration-adjacent; see Notes) |
| 23 | #281 | L | P3 | Discovery: 'Missed it?' and Discover shelves for Sonarr users (design slice 8) | Depends on: Add a series: richer results; Sonarr dashboard |
| 24 | #282 | M | P3 | Service status page: version, health, disk space, root folders, tasks running | Depends on: #251 (service page) |
| 25 | #269 | M | P4 | Manage episode files: change quality, language or release group, delete several | Depends on: Series page seasons follow Sonarr (season menu entry) |
| 26 | #271 | S | P4 | Calendar feed: show and copy the iCal address | None |
| 27 | #277 | L | P4 | Import existing series from a root folder | Depends on: Add a series: richer results |
| 28 | #283 | S | P4 | Read-only System pages: tasks, updates available and events | Depends on: Service status page |
| 29 | #284 | S | P4 | Display preferences: relative dates, 24-hour time, first day of the week | None |
| 30 | #285 | S | P4 | Quick actions on rows: swipe and long press instead of keyboard shortcuts | Depends on: Episode rows show status; Wanted: sort and monitor selected |

30 stories; sizes S (under a day), M (a pull request of a day or two), L (several pull requests or a design decision).

## 5. Colour and icon semantics

| Meaning | Sonarr (frontend source) | The app (UX direction and #250) | Difference |
|---|---|---|---|
| Series complete, continuing | primary (blue) bar | Downloaded (green) | Add a Continuing chip so the information is kept (#257). |
| Series complete, ended | success (green) bar | Downloaded (green) | Ended chip (#257, #263). |
| Missing and monitored | danger (red) | Missing (red) | Same. |
| Missing and unmonitored | warning (orange) | Not monitored (grey) | Deliberate: grey says 'ignored', amber is kept for 'something I started is stuck'. |
| Downloading | purple | Downloading (purple) | Same. |
| Queue import pending or blocked | purple or orange | Needs attention (amber) | Same in meaning. |
| Calendar: on air now | a state with its own colour | Not yet shown | #270. |
| Episode: TBA, not aired, unmonitored, missing | clock, calendar, bookmark and warning icons | Unreleased and Not monitored states | Icons per state plus words (#265). |
| Colour-impaired mode | a global switch | not needed | Every state carries an icon and a word. |

## 6. Conflicts and corrections

No open issue conflicts with Sonarr's behaviour. Conflicts are with the merged UX direction (`docs/design/sonarr-ux-direction.md`, #249) and are carried in the stories so that builders see them:

1. Series page: the UX direction replaces the season accordion with season chips and moves existing actions behind the overflow menu (section 2.4). Sonarr keeps season-level actions (search, interactive search, preview rename, manage files, history) and a progress label on every season. Correction: keep those on the season, not in the series menu (#264).
2. Stats: the UX direction's Stats screen (section 2.7) shows downloaded against aired per day. Sonarr 5's Statistics page is library composition (status, type, episode state, quality profile, quality, tag). Correction: do both (#279).
3. Colours: the UX direction has one Downloaded green; Sonarr's bar is blue for a complete continuing series and green for an ended one. Correction: keep the green and show Continuing and Ended as chips (#257, #263).
4. Issue #234 (error banner stays until Retry) is consistent with Sonarr, whose frontend refetches on reconnect; a comment with the reference was added.
5. Slice 1 of the UX direction (state colours) is #250; its tokens are used by every story here. #255 (reconcile service and item state colours) is a dependency of nothing here but should land before #250 and #251 are both merged.

## 7. Decisions for the owner

- #271 the iCal feed address contains the API key; may the app show and copy it on request?
- #277 import existing series: wanted at all? Proposed: no, until a user without a library asks.
- #268 typing a series path on the phone: acceptable, or leave the path to the server?

## 8. Sonarr source references

`frontend/src/` of tag v4.0.20.3014: `Series/Index`, `Series/Details`, `Episode`, `EpisodeFile`, `Calendar`, `Activity`, `Wanted`, `InteractiveSearch`, `AddSeries`, `Store/Actions` (columns, filters and sort keys are defined in the actions files), `System`, `Settings`. `develop`: `Statistics`, `InteractiveSearch/InteractiveSearchCard.tsx`, `Calendar/Events/getCalendarStatusLabel.ts`.
