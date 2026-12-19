# Sonarr UX direction: a 90s TV guide, built on Material 3

Since 2026-12-19 the first screen and the overall look follow [discovery-first.md](discovery-first.md);
the calendar grid, the state colours and the artwork rules below still hold.

Status: proposal for the owner to react to. Nothing here is built. Written after v0.2.0-beta.1,
when the owner called the app functionally fine but not good enough: no graphics, no colour, a
generic icon for every episode, lists where calendars should be.

Open the three mockups in a browser (plain HTML, no scripts, no external assets):

- [Home service picker](mockups/home.html)
- [Series page](mockups/series.html)
- [Calendar week guide grid](mockups/calendar-week.html)

## 0. What the owner asked for, and what that means

| Owner said | Design answer |
|---|---|
| Home is a selection of services, a logo per service | Home becomes a row of channel tiles, one per instance. Tap opens that service's dashboard. |
| Generic computer icon for episodes | Every episode row shows its screencap; if it has none, the show's poster crop. A glyph is the last fallback only. |
| "Much more graphics and colours" | Poster, fanart header, clearlogo, screencaps everywhere; bold state colour on every item. |
| Missing red, downloading purple, downloaded green | Fixed state colours (section 1.3), each with icon and word. |
| Just enough information, detail on click | Two rows of metadata at most in lists; everything else one tap deeper. |
| Calendars must be real calendars | Month grid and a week "guide" grid (shows as rows, days as columns). Agenda stays as the third view. |
| Lots of stats | A Stats screen: downloaded per day against episodes aired, per week, storage. |
| Caught-up shows: make a new episode obvious | A "New" marker with a precise rule (section 2.8), cleared by looking. |
| TV guide of the 90s | Channel-guide metaphors: grid, "Now / Next", channel tiles, a dark blue-black base with a yellow accent. |
| Finding shows I missed | A Discover shelf, "Missed it?", fed by Seerr when linked (section 2.9). |

## 1. Design concept

### 1.1 The metaphor

The 90s cable guide (Prevue Channel, TV Guide on screen) had four ideas worth keeping:

1. A grid: channels down the side, time across the top, programme cells that are as wide as they
   last. Here: shows down the side, days across the top, an episode cell per airing.
2. "Now" and "Next". A highlighted cell for what is on, a quieter one for what follows. Here: an
   "Airing today" and "Up next" rail on the Sonarr dashboard.
3. Channel logos as navigation. Here: a tile per service on Home.
4. Saturated colour on a dark ground, with one loud accent (the guide's yellow) for the cursor.

The execution stays Material 3 and the existing conventions of `docs/standards/ui.md`: 4-step
spacing, one screen margin, platform transitions, no emoji. What changes is how much colour and
artwork there is and where the colour comes from.

### 1.2 Palette

Dark is the first design; light is derived from it and held to the same contrast rules. Contrast
ratios were computed (WCAG 2.x relative luminance), not estimated. Text needs 4.5:1, large text
(18 pt or 14 pt bold and up) and icons 3:1.

Surfaces and text:

| Token | Dark | Light | Role |
|---|---|---|---|
| `guideBg` | `#0B0F17` | `#F4F6FA` | Screen background |
| `guideSurface` | `#141A24` | `#FFFFFF` | Cards, rows, grid cells |
| `guideSurfaceHigh` | `#1E2634` | `#E8ECF3` | Raised cells, the today column, chips |
| `guideLine` | `#2F394A` | `#C9D1DE` | Grid lines and dividers (decorative, no contrast rule) |
| `guideText` | `#EAF0F8` | `#141A24` | Primary text |
| `guideTextMuted` | `#A7B3C4` | `#4A5668` | Secondary text |
| `guideAccent` | `#FFD23F` | `#7A5B00` | The cursor: today, "Now", "New" |
| `guideOnAccent` | `#0B0F17` | `#FFFFFF` | Text on an accent fill |
| `guideLink` | `#7CC4FF` | `#0B5CAD` | Links and the focused tab |

Text contrast against `guideBg` / `guideSurface` / `guideSurfaceHigh`:

| Token | Dark | Light |
|---|---|---|
| `guideText` | 16.7 / 15.2 / 13.3 | 16.1 / 17.5 / 14.7 |
| `guideTextMuted` | 9.0 / 8.2 / 7.2 | 6.9 / 7.4 / 6.3 |
| `guideAccent` as text | 13.3 / 12.1 / 10.5 | 5.8 / 6.3 / 5.3 |
| `guideLink` | 10.2 / 9.3 / 8.1 | 6.2 / 6.7 / 5.6 |

`guideAccent` is a yellow on dark and a dark amber on light, so it reads as text on both. As a
fill (the "Now" bar, the "New" badge) the dark theme's yellow takes `guideOnAccent` text at 13.3:1;
the light theme's amber takes white text at 6.3:1 (the amber against `guideBg` is 5.8:1).

Dynamic colour (a user option, FR-064) keeps working for the Material scheme (primary, secondary,
containers, app bars, buttons). The guide tokens above and the state colours below do not follow
it: a state that changes hue with the wallpaper stops being "red means missing". This is a change
to the standard "nothing may rely on a particular hue": state colours rely on a hue by design, and
are always accompanied by icon and word.

### 1.3 State colours

Seven states exist already (`ItemState`, `packages/core/lib/src/models/item_state.dart`), mapped
today in `apps/arr_client/lib/features/library/state_appearance.dart` to the colour scheme
(downloading is the tertiary colour, downloaded the primary, missing and needs-attention both the
error colour). That is why the app looks monochrome: the states are not distinguishable by hue.

Each state gets a colour for text and icons on a surface (`ink`) and a solid colour for ribbons and
chips with white text (`fill`). Contrast of `ink` against `guideBg` / `guideSurface` /
`guideSurfaceHigh`, and of white on `fill`:

| State | Icon | Label | Dark ink | Light ink | Dark fill | Light fill |
|---|---|---|---|---|---|---|
| Missing (red) | `error_outline` | Missing | `#FF6B6B` (6.9/6.3/5.5) | `#C62828` (5.2/5.6/4.7) | `#B3261E` (6.5) | `#C62828` (5.6) |
| Downloading (purple) | `downloading` | Downloading | `#B794FF` (7.9/7.2/6.3) | `#6A32C9` (6.7/7.2/6.1) | `#6D3FD0` (6.4) | `#6A32C9` (7.2) |
| Downloaded (green) | `check_circle` | Downloaded | `#4ADE80` (11.0/10.0/8.7) | `#146C34` (6.0/6.5/5.5) | `#1B7F3B` (5.1) | `#146C34` (6.5) |
| Partly downloaded (teal) | `incomplete_circle` | Partly downloaded | `#2DD4BF` (10.3/9.4/8.2) | `#00705F` (5.6/6.0/5.1) | `#0F766E` (5.5) | `#00705F` (6.0) |
| Needs attention (amber) | `warning_amber` | Needs attention | `#FFB020` (10.5/9.6/8.3) | `#8A5300` (5.9/6.3/5.3) | `#8A5300` (6.3) | `#8A5300` (6.3) |
| Unreleased (steel blue) | `schedule` | Not out yet | `#8FB4E8` (9.0/8.2/7.1) | `#2F5D9E` (6.1/6.6/5.6) | `#2F4A73` (8.9) | `#2F5D9E` (6.6) |
| Unmonitored (grey) | `bookmark_border` | Not monitored | `#9AA5B5` (7.7/7.0/6.1) | `#5B6676` (5.4/5.8/4.9) | `#4A5364` (7.7) | `#5B6676` (5.8) |

Rules:

- Never colour alone: every use shows the icon and the word, or the icon with a semantic label where
  a word does not fit (a ribbon on a poster is the icon, with the label read by TalkBack).
- Missing and needs attention differ in hue (red, amber) and in icon. They are two states today
  sharing one colour; the owner's "not downloaded = red" applies to Missing only. Amber carries
  "something is wrong with a download I already started", which is different advice.
- Downloading is the only state that moves: a thin progress bar under the row, driven by the queue
  percentage the app already reads. With reduced motion the bar is static.
- A container (series, season) shows its state as a segmented bar: green share downloaded, red share
  missing, purple share downloading, grey the rest, so "9 of 10" is seen, not read. The word is the
  count ("9 of 10 downloaded") plus the state of the container.
- The existing precedence in `ItemState.resolve` stays: downloading, then needs attention, then
  downloaded, partial, unmonitored, unreleased, missing.

Implementation: a `ThemeExtension` (`ArrStateColors`) in `packages/ui` holding `ink` and `fill` per
state for each brightness, so screens never contain a hex value (`docs/standards/ui.md`). The
true-black theme uses the dark values over `#000000`; all ratios above only improve.

### 1.4 Typography

Android system font (Roboto), Material 3 roles, no custom font. The guide look comes from weight,
case and layout, not a typeface.

| Role | Size / line | Weight | Use |
|---|---|---|---|
| `displaySmall` | 36 / 44 | 700 | Stat numbers on the dashboard and Stats |
| `headlineSmall` | 24 / 32 | 700 | Series title on the fanart header |
| `titleMedium` | 16 / 24 | 600 | Row titles, tile names |
| `bodyMedium` | 14 / 20 | 400 | Overview, metadata |
| `labelLarge` | 14 / 20 | 600 | Chips, ribbons, button text |
| `labelSmall` | 11 / 16 | 600 | Grid headers (MON 02), badges |

All sizes scale with the system font setting. Rows and tiles take their height from the scaled text,
as `library_tiles.dart` already does for 1,500-item lists. Grid headers and badges use sentence case
or abbreviations from the locale; no tracked uppercase.

### 1.5 Spacing, shape, elevation

- Spacing steps stay 4, 8, 12, 16, 24, 32; screen margin 16 (24 from 600 dp).
- Shape: posters and screencaps 8 dp corners; tiles and cards 16; chips and ribbons full pill or 4.
- Elevation by surface colour, not shadow: `guideSurface` on `guideBg`, `guideSurfaceHigh` for raised.
- A scrim (a dark-to-transparent gradient) is allowed only to keep text legible over artwork (the
  fanart header, titles over a screencap). This is a narrow exception to "no decorative gradients" in
  `docs/standards/ui.md`, which it should be amended to say.

### 1.6 Card and row anatomy

```
Poster card (grid, 2:3)             Episode row (list, 16:9 thumbnail)
+------------------+                +----------+--------------------------------+
|[Missing 3]  (NEW)|  ribbon, badge |          | 4x07  Title of the episode     |
|                  |                | screencap| Tue 2 Dec, 21:00  45 min       |
|     poster       |                | + status | [icon] Missing        [search] |
|                  |                | ribbon   |                                |
|==========        |  progress bar  +----------+--------------------------------+
+------------------+                  state-coloured 4 dp left edge on the row
Title (1 line)
Network, 3 seasons
```

- The status ribbon sits on the artwork's top-left corner: fill colour, icon and the count or word.
- "New" badge: top-right, accent fill, only while the rule in section 2.8 holds.
- Rows have a 4 dp left edge in the state's `ink` colour, which is the "colours the item" the owner
  asked for even when a screencap is missing.
- Two lines of text under a title at most. Detail is on the next screen.

### 1.7 Motion

Platform shared-axis transitions between screens; poster to header uses a shared-element
(`Hero`) fade. The only repeating animation is the download progress bar; no pulsing badges.
Everything respects `MediaQuery.disableAnimations`: transitions become cuts, progress bars static,
the "Now" marker a static bar. Image fade-in is 150 ms and skipped with reduced motion.

## 2. Screens

Navigation stays as is (Home, Library, Discover, Activity, More; `AppDestination`). Home changes
meaning; the others change content. Navigation is still decided by capabilities, not service type
(`contracts/navigation.md`): "service dashboards" are an extension point a module provides, and
Sonarr is the first.

### 2.1 Home: the service picker

Home becomes channel tiles, one per enabled instance of the active profile, plus the guide's
"ticker" of what needs attention.

```
+----------------------------------------------+
| arr-client                     [profile] [?] |
|                                              |
| Channels                                     |
| +-----------------+ +-----------------+      |
| | [S glyph]       | | [R glyph]       |      |
| | Sonarr          | | Radarr          |      |
| | (3 Missing)     | | (1 Downloading) |      |
| | (2 New) (1 Dl)  | | (5 Missing)     |      |
| +-----------------+ +-----------------+      |
| +-----------------+ +-----------------+      |
| | Lidarr          | | Seerr           |      |
| | All caught up   | | 2 pending       |      |
| +-----------------+ +-----------------+      |
|                                              |
| Now showing (across services)                |
| [screencap][screencap][screencap] ->         |
|                                              |
| Needs attention: 1 health warning, 78% disk  |
+----------------------------------------------+
```

- Tile: coloured by the service (section 4), a glyph, the instance name, up to three status chips
  from live data, each with icon and number: Missing (red), Downloading (purple), New (accent).
  No chips means one line, "All caught up" (with a check icon). An unreachable instance shows the
  warning icon and "Unreachable", tappable to retry, and never blocks other tiles (FR-074).
- Tap opens the service's dashboard (2.2 for Sonarr). Long press opens the existing instance
  settings (today's tap target). Services without a dashboard yet open their library.
- Two instances of one service get two tiles with their names, so the instance name is always
  shown, as FR-010 story 2 scenario 7 requires.
- Below the tiles, the present Home sections stay but collapse into one "Now showing" rail
  (upcoming and downloaded today, as screencaps) and a "Needs attention" line (health, disk).
  Requests, disk space and areas move to the Radarr/Seerr dashboards and More as those get theirs.
- Chip data: per instance, from endpoints the app already reads (queue, wanted missing totalRecords,
  calendar), see section 3.

### 2.2 Sonarr dashboard

```
+----------------------------------------------+
| < Sonarr                          [cal][stats]|
|                                              |
| Now & next            Tuesday 2 Dec          |
| +--------+--------+--------+--------+        |
| |screencap NOW    | NEXT 21:00      | ...     |
| |Show 4x07 [Dl]   | Show 2x03 [Soon]|         |
| +--------+--------+--------+--------+        |
|                                              |
| New for you                       (4)        |
| [poster NEW][poster NEW][poster NEW] ->      |
|                                              |
| This week   Aired 14 | Downloaded 12 | Miss 2|
| ||||||||||||||||||||||||  86%                |
| Mon Tue Wed Thu Fri Sat Sun   (bars)         |
|                                              |
| Missing (23) ->      Downloading (2) ->      |
| Missed it? Discover shows you may like ->    |
+----------------------------------------------+
```

- "Now & next" rail: horizontal 16:9 cells, today's airings first. A cell is "Aired" (guide yellow
  "Now" bar for the last 3 hours of its slot, using `airDateUtc` and `runtime`) or "Next" with the
  local time. Each cell carries a state ribbon, so one sees at once which of tonight's shows are
  already downloaded.
- "New for you" shelf: series with the new-episode marker (2.8), posters with badge, newest first.
  This is the answer to "caught up, but something arrived".
- Stat tiles: three numbers for the week with `displaySmall`, a segmented bar, and a seven-day
  mini bar chart (downloaded per day against aired per day). Tap opens Stats (2.7).
- Links to Missing (the Wanted screen), Downloading (Activity queue filtered to Sonarr), Discover.
- Pull to refresh; every block loads, fails and retries on its own, as Home sections do today.

### 2.3 Library

Grid (default) and list stay (`LibraryLayout`), restyled.

```
Grid                                         List
+------+ +------+ +------+                   +-----+ Show title            [ribbon]
|[3 M]N| |[done]| |[1 Dl]|                   |thumb| Network . 3 seasons
|poster| |poster| |poster|                   |2:3  | 9 of 10  ||||||||||.
+------+ +------+ +------+                   +-----+ [icon] Downloaded
Title    Title    Title
```

- Grid: poster, state ribbon top-left (icon plus the number of missing episodes where relevant),
  "New" badge top-right, a 4 dp segmented progress bar at the bottom edge of the poster, title below,
  one line of secondary text (network or year). Columns from width: 3 on phones, more on wide
  screens (already how the app decides layout).
- List: 56x84 poster thumbnail, title, one metadata line, the segmented bar, and the state line
  with icon. The left edge takes the state colour.
- Filter chips on top for the common cases: All, New, Missing, Downloading, Airing, Ended; the full
  filter sheet remains. Sort adds "Newest episode" (by the last import time, section 2.8).
- Missing poster: a flat tile in the state's `fill`, the first letters of the title, and the glyph;
  never the generic icon on grey.

### 2.4 Series page

```
+----------------------------------------------+
| <   [fanart, scrim]                      [...] |
|     [clearlogo or Title]                      |
|     [poster]  2019 . HBO . Ended . 8 seasons |
|               9.1  [Downloaded] [NEW 2]      |
|  Overview, two lines, "more"                  |
|  [Search] [Monitor on] [Edit]                 |
| Season chips:  (S3 [!2]) (S2 [ok]) (S1 [ok])  |
| Season 3  6 of 8   ||||||||..                 |
| +-------+ 3x08  Title        Sun 30 Nov      |
| |screen | [New] [Downloaded]  1080p . 2.1 GB |
| +-------+                                    |
| +-------+ 3x07  Title        Sun 23 Nov      |
| |screen | [Missing]                [search]  |
| +-------+                                    |
+----------------------------------------------+
```

- Header: the series' fanart (cropped to 16:9, with a scrim), the clearlogo where Sonarr has one
  (else the title in `headlineSmall`), poster inset. Fanart is the heaviest image of the app:
  fetched once, cached, and decoded at screen width.
- Season chips replace the season accordion as navigation: each chip shows the season number and
  its state icon, and "!" with a count when episodes are missing. Selecting a chip shows that
  season's episode rows below. The newest season is selected on open, or the one holding a new
  episode.
- Episode row: 16:9 screencap (Sonarr `screenshot` image), number and title, air date, state,
  and for a downloaded episode the quality and size. Missing and unreleased show a search action or
  the air date. Episodes without a screencap use the series poster cropped to 16:9, then fanart.
- Tapping a row opens the episode page (2.5). Existing actions (monitor toggles, search, delete,
  history, releases) remain, moved behind the overflow menu and the season header.

### 2.5 Episode page

Screencap hero (16:9, full width, scrim), `3x08 Title`, series name as a link back, air date with
"aired 3 days ago" or "airs in 2 days", the state as a large chip, overview, then the file block
(quality, size, languages, codecs, added date), the download progress slot, history and the
releases action. This is today's `episode_detail.dart` with the hero larger and the state coloured.
Previous and next episode buttons at the bottom, so one can step through a season.

### 2.6 Calendar

Three views, switchable with a segmented control: Month, Week (guide), Agenda. They replace the
list-shaped views the owner objected to. The existing `month_grid.dart` shows a count per day; the
agenda and the "downloaded" view stay.

Month:

```
        December 2026                  < >
 Mon  Tue  Wed  Thu  Fri  Sat  Sun
 .    1    2*   3    4    5    6
      ##   ###  #         ##
 [ per cell: up to 3 poster thumbs or coloured dots, "+2" ]
 ----------------------------------------------
 Tue 2 Dec   Aired 4 . Downloaded 3 . Missing 1   <- selected day's stats
 [episode rows for the selected day]
```

- Each day cell shows up to three small poster squares with a state-coloured bottom edge and a "+n"
  overflow; at 200% text it shows dots by state with counts instead. Today has the accent outline.
- The strip under the grid is the per-day stat: aired, downloaded, missing, as three icon-and-number
  items, then that day's episode rows.

Week (the TV guide):

```
              Mon 1    Tue 2*    Wed 3    Thu 4    Fri 5    Sat 6    Sun 7
 Show A      [4x07 v] [       ] [       ] ...
 Show B      [       ] [2x03 .] [       ]
 Show C      [1x01 !] ...
```

- Rows are shows with something that week; columns are the seven days; the cell is the episode,
  coloured by state, with number, an icon and, on wide screens, the air time. The show's name
  is a sticky first column with a small poster. The today column has the accent header and a
  slightly raised surface; "Now" is a thin accent bar at the current time within the day only on the
  today column when airtimes are shown.
- Phones fit about 3.5 day columns on screen with horizontal scroll and a sticky show column; the
  week header scrolls with the grid. Tablets and wide windows show all seven.
- A cell is at least 48x48 dp. Rows have a day-summary footer: aired, downloaded.
- Daily shows (talk shows, soaps) would give seven cells per row: they collapse to a single wide
  cell labelled "Daily, 5 episodes" with a segmented bar, tapping opens the day list.

Agenda: today's list, with screencap thumbnails, grouped by day with a sticky day header carrying
the same per-day stat.

### 2.7 Stats

Reached from the Sonarr dashboard tile and More. All charts use the state colours plus patterns
(solid, hatched), and each chart has a text summary and a "table" toggle for TalkBack.

```
Last 14 days  (7 | 14 | 30 | 90)
Downloaded 86 / Aired 101        85%
 |         ##                    paired bars per day:
 | ## ##   ## ##      ##          green = downloaded that day
 | ## ## ##  ## ## ## ##          outline = aired that day
 +--M--T--W--T--F--S--S--        and a line for the running backlog (missing)

Per week      (same chart, weekly bars, 12 weeks)
Storage       (free per root folder as a bar, top 10 series by size as a ranked bar list)
Library       (series count by status: continuing, ended; monitored vs not; by network, top 8)
```

- Downloaded per day: count of `downloadFolderImported` history events by local day against episodes
  aired that day (calendar, `airDateUtc` in the viewer's local day, monitored and not). Both numbers
  and the ratio are shown, never only a chart.
- Storage: on 4.0.20.3014 and 5.0.0.3041 every import event carries the file size (`data.size`; 20 of
  20 and 4 of 4 events in the contract fixtures), so downloaded gigabytes per day is available. The
  4.0.0.748 fixtures have 4 import events and none has it. There the app falls back to the `size` of
  the episode files of that day's imported episodes (`episodefile?seriesId=` or `episodefile/{id}`,
  matched by `data.fileId` or the episode's `episodeFileId`), and where that is not read the bytes
  are left empty and the chart shows counts only. Used space per series is `statistics.sizeOnDisk`; free space comes from `diskspace`.
  Sonarr keeps no history of free space, so no free-space trend (the app would have to store its
  own samples; not proposed).
- Window: 90 days at most. Aggregation happens once and is cached (section 3.4).

### 2.8 "Caught up" and "New episode": exact rules

Sonarr has no "watched" concept; the app does not know what the owner has watched. What the app can
know is what arrived since the owner last looked. The marker therefore means "new since you last
opened this show", which is the honest version of the owner's request.

Data, from Sonarr (verified in the contract fixtures of 4.0.0.748, 4.0.20.3014, 5.0.0.3041):

- `episode.hasFile`, `episode.monitored`, `episode.airDateUtc`, `episode.episodeFileId`.
- `episodeFile.dateAdded`: when the file was imported. This is the "added" time of an episode; an
  `episode` record has no `added` field (only a series does: `series.added`). Where `includeEpisodeFile`
  is ignored (4.0.0.748 does that, see `sonarr_api.dart`), the app reads `episodefile?seriesId=`, as it
  already does.
- `history` events of type `downloadFolderImported` carry `date` and a top-level `episodeId` in every
  fixture set, so the episode is known without `includeEpisode`; `episode` (with its own `id`, and
  `series` with `includeSeries`) is nested in the event only when asked for. That gives the same
  fact when the file list is not at hand (Home and dashboard, which do not load every series' files).
- Filters: `GET /history` takes `eventType` as an int array (`downloadFolderImported` is 3 in Sonarr's
  `EpisodeHistoryEventType`), while `GET /history/since` takes the enum. The app sends `3` to both
  today (`importEventNumber`, `servarr_calendar.dart`); slice 6 and 7 add a contract test for the
  `history/since` form on each of the three versions before relying on it.

Local state, new: per series (per instance and `seriesId`), `lastSeenAt` (UTC). Stored in the app
database (a small table beside the existing cache; one migration). It is set when the series page
has been open and visible for at least 2 seconds, and by "Mark all as seen" on the shelf. Never sent
anywhere, and included in backup export only if the owner wants it (default no: it is a view state).

Definitions, for a series S with `seenAt = lastSeenAt(S)`, or `S.added` if the series was never
opened (so a show added today is "new" until opened, not forever):

- New episode: a monitored-or-not episode E where `E.hasFile` and `E.file.dateAdded > seenAt`.
- Series is "New": it has at least one New episode. The badge shows the count (`NEW 2`).
- "Caught up": every monitored episode with `airDateUtc <= now` has a file (the series state is
  `downloaded`), and there is no New episode. The series shows "Caught up" in green.
- "Caught up, but new": downloaded state with a New episode. This is the case the owner described.
  The row shows the green Downloaded state and the accent "New" badge, side by side.
- "Waiting": caught up, with a monitored episode still to air (`nextAiring`): shows "Next: Tue 9 Dec".
- Aired but not downloaded stays Missing (red), independent of seen state. A show with nothing wanted
  that is "Ended" shows Downloaded and Ended.

Clearing: the marker disappears when the series page is opened and seen. The library "New" filter and
the dashboard shelf are computed from the same rule, so they never disagree.

Cost: per-series file dates are not in `GET series`. The cheap signal is `statistics.episodeFileCount`
and `statistics.previousAiring`; the app stores the last seen `episodeFileCount` and `previousAiring`
with `lastSeenAt` and treats a rise in the file count, or a newer `previousAiring` that has a file, as
the "possibly new" trigger. It fetches episode files only for those series. For 1,500 series that is a
handful of calls per refresh, not 1,500. History events since the last check (`history/since?date=`)
give the exact episodes for the badge count.

### 2.9 Discovery: "Missed it?"

What exists, and what each gives:

| Source | What it gives | Needs | Fits SC-007? |
|---|---|---|---|
| Sonarr `series/lookup?term=` (also `tvdb:`, `tmdb:`, `imdb:`) | Search by name or id; results with poster, overview, ratings, `tvdbId`. No browse, no trending. | Nothing | Yes, an instance |
| Sonarr `/importlist` (and `/importlistexclusion`) | The lists the owner configured in Sonarr (Trakt, Plex, IMDb, TMDb lists): which exist, which are enabled. Items of a list are added by Sonarr itself, not offered to the app. Exclusions are shows the owner removed and told Sonarr never to re-add. | Nothing, read only (editing lists is out of scope, FR-019) | Yes |
| Seerr `/discover/trending`, `/discover/tv`, `/discover/tv/upcoming`, by genre and network, `/tv/{id}/recommendations`, `/tv/{id}/similar` | Real trending, popular, upcoming, recommendations, each with `tvdbId` and poster. The app already models trending, popular and upcoming (`DiscoveryCategory`) | A linked Seerr instance (module exists) | Yes, an instance |
| TMDb API directly | Same data as Seerr, plus watch providers | A key; the API terms require attribution | No, a new host |
| Trakt API | Trending, popular, anticipated, per-user recommendations | A client id (and OAuth for personal lists) | No, a new host |
| TVMaze | No key, free; schedule of what airs when; no trending | Nothing | No, a new host |

Plan:

1. Phase A, no new hosts: "Missed it?" shelf and a Discover section built from Seerr, filtered to
   what is not in the Sonarr library (match on `tvdbId` or `tmdbId`, which the app already does for
   dedupe in search, story 3 scenario 6). Tapping shows the title with the add form already in the
   app (instance, root folder, profile, monitor, search now) or "Request" if the owner prefers to go
   through Seerr. Categories as chips: Trending, Popular, Upcoming, by genre, by network. "Because you
   have X": Seerr `recommendations` of the owner's most recently downloaded shows.
2. Without Seerr: the search screen with Sonarr lookup only, plus the owner's import lists listed
   read-only so the owner can see what Sonarr is already syncing. No false promise of trending.
3. Phase B, only if the owner decides: a direct source (TMDb with the owner's own key, entered in
   settings, or Trakt). This needs a spec change: SC-007 limits connections to configured instances
   and artwork hosts, and the settings and docs would name the host. It would be a per-source opt-in with the
   host listed in the settings and the docs, like third-party artwork.

"Not in the library" is also useful on its own: a show the owner has but never monitors or never
downloaded is marked "Not monitored" in discovery rows, with a one-tap "Monitor".

## 3. Data needs

### 3.1 Per screen

| Screen | Endpoint and fields | Already used? |
|---|---|---|
| Home chips | `queue` (count, downloading), `wanted/missing?pageSize=1` (`totalRecords`), `calendar` (today), `health` | Mostly yes |
| Dashboard now and next | `calendar?start&end&includeSeries=true&includeEpisodeImages=true`: `airDateUtc`, `runtime`, `hasFile`, `monitored`, `series.images`, `images` (episode `screenshot`) | calendar and `includeSeries` yes; `includeEpisodeImages` no |
| New shelf | Series list `statistics` (`episodeFileCount`, `previousAiring`, `nextAiring`), `episodefile?seriesId=` (`dateAdded`), `history/since?date=&eventType=` (3, import) | `history/since` yes |
| Library | `series`: `images` (poster, banner, fanart, clearlogo), `statistics` (`episodeCount`, `episodeFileCount`, `totalEpisodeCount`, `sizeOnDisk`, `percentOfEpisodes`), `status`, `network`, `added`, `monitored` | Yes (clearlogo not parsed) |
| Series page | `series/{id}` plus `episode?seriesId=&includeImages=true&includeEpisodeFile=true` (`images` has `coverType: screenshot`), `queue` for progress | Yes (screenshot parsed as `other`) |
| Episode page | `episode/{id}` with `includeImages`, `episodefile/{id}` | Yes |
| Calendar | `calendar?start&end&unmonitored=true&includeSeries=true&includeEpisodeImages=true`, one range per visible month or week, plus the previous and next range prefetched | Partly |
| Stats | `history?eventType=3&sortKey=date&sortDirection=descending` paged to the window (`date`, `data.size` where present, `episodeId`), `calendar` for the aired side, `diskspace`, `series` statistics | Imports yes; not paged over 90 days |
| Discovery | Seerr `discover/*`, `tv/{id}/recommendations`; Sonarr `series/lookup`, `importlist`, `importlistexclusion` | Seerr discover yes |

Version notes: 4.0.0.748 ignores `includeSeries` and `includeEpisodeFile` on some endpoints (the
code already compensates in `sonarr_api.dart`); `MediaCover` URLs carry `?lastWrite=` on 4.x and
`?h=` on 5.x (`contracts/upstream-apis.md`). Each new parameter gets a fixture in all three
fixture sets (4.0.0.748, 4.0.20.3014, 5.0.0.3041) before the screen depends on it. Image types:
`MediaImageType` has no `clearLogo` or `screenshot` today; both are added, and Sonarr's untyped
episode screenshot (currently `other`) is mapped explicitly.

### 3.2 Artwork rules

- Source order for a picture: the instance's `MediaCover` (credentialed, already supported), then the
  public `remoteUrl` if "Load artwork from public hosts" is on. Unchanged (decisions.md, 2026-11-26).
- Sizes: Sonarr serves poster at 500x750, banner 758x140, fanart 1280x720, screenshots 640x360 (the
  server's own resized copies where it has them; `MediaCover/{id}/poster-250.jpg` style variants
  exist and are preferred for thumbnails when the file is there).
- Decode at display size (`ResizeImage`, already in `ArtworkPoster`), widths in 64 px steps.

### 3.3 Cache and performance budget

- Memory: the Flutter image cache capped at 120 MB decoded; thumbnails at 2x (a 56 dp thumbnail
  decodes at 112 px).
- Disk: the existing artwork cache (`packages/core/lib/src/artwork/artwork_cache.dart`) keeps a
  separate directory per instance, each capped at 100 MB (`_maximumBytes`). Settings has only "Clear
  cache" (`clear_cache_tile.dart`, `cache_clear_controller.dart`), no user-set cap. Screencaps raise
  the volume, so whether 100 MB per instance still holds a large library's posters plus thumbnails is
  to be measured in slice 2; a user-set cap in settings would be new work, proposed only if that
  measurement says the default is too small.
- Budget per screen on a mid-range phone: library grid at 60 fps scrolling through 1,500 posters,
  first useful content under 1 s from cache, under 3 s cold on a LAN. Images load lazily; nothing
  offscreen is decoded; scroll speed above a threshold defers loads.
- Episode screencaps are the new volume: a series with 200 episodes must not fetch 200 images on
  open. Only rows in or near the viewport load; the season chips load their season on selection.
- Fanart is only fetched on the series page, never in lists.
- Network: no new polling. Dashboard blocks refresh when shown or pulled, as Home does.

### 3.4 Stats storage

History is paged; 90 days of a busy library can be thousands of events. The app keeps a small
`daily_counts` table (instance, local day, downloaded count, bytes (nullable: empty where neither `data.size` nor file sizes were read), aired count) in the app database,
refreshed incrementally: on open, fetch history events newer than the newest stored, recompute the
last two days, and fill earlier days once. "Local day" follows the device's time zone at read time,
using the same day logic as the calendar (the CI step that tests "calendar days east and west of
UTC" must cover it); a change of time zone recomputes from raw event times, so store event times per
day bucket in UTC hours (24 buckets per day) rather than a final local day.

## 4. Logos

Question: may the repository ship the Sonarr, Radarr and other Servarr logos?

Findings:

- Sonarr's repository has a `Logo/` folder (SVG and PNG at several sizes). The folder has no
  licence or trademark file. The repository is GPL-3.0 (`LICENSE.md`), whose text does not mention logos
  and which expressly allows a project to decline trademark rights (section 7). The logos are
  therefore not clearly licensed for reuse by others, and the project name and mark are the
  project's trademark under general law. Radarr, Lidarr, Readarr, Prowlarr and Bazarr are in the
  same position as far as could be established; Seerr, qBittorrent likewise.
- This repository ships no third-party logos today (a search finds none), has no asset checks in
  `.github/scripts/check_repo.py` (it checks links, task ids, labels, F-Droid metadata and integration
  weights), and `docs/decisions/` has no decision about logos. F-Droid inclusion also needs
  assets that are clearly free, which "GPL repository, no stated licence on the folder" is not.
- The app already says it is a companion and not the services themselves; using a project's mark as
  a tile in an unaffiliated app is the usual "nominative use", but it is a legal judgement and not
  needed.

Recommendation: do not include any service logo. Original tiles, one per service, made of a colour
and a glyph that the app owns, with the service's name beside it. White text on each fill passes 4.5:1:

| Service | Tile colour (dark and light) | Glyph (Material icon, original composition) |
|---|---|---|
| Sonarr | `#1F6FEB` | `tv` |
| Radarr | `#8A5A00` | `movie` |
| Lidarr | `#0E7C66` | `album` |
| Readarr | `#8E3B46` | `menu_book` |
| Prowlarr | `#C2410C` | `travel_explore` |
| Bazarr | `#A23B72` | `subtitles` |
| Seerr | `#0F6E8C` | `how_to_vote` |
| qBittorrent | `#2563A8` | `downloading` |

These colours are only identifiers on tiles, separate from the state colours, and none is the red,
purple or green of a state. White text on each fill is at least 4.6:1 (Sonarr 4.6, Radarr 5.9, Lidarr
5.1, Readarr 7.3, Prowlarr 5.2, Bazarr 6.2, Seerr 5.8, qBittorrent 6.1). The tile colour is the same in
light and dark.

If the owner wants the real logos: ask each project in writing (an issue on its repository) for
permission and a licence statement for the SVG, add the file under `assets/logos/` with the licence
in `NOTICES`, and extend `check_repo.py` to fail if an image file appears without a licence line.
Not recommended before the project replies.

## 5. Accessibility, performance, testing

Accessibility:

- State is icon, word and colour (1.3). Ribbons and badges are exposed to TalkBack as part of the
  row's single label ("Show A, season 4 episode 7, Tuesday 2 December, Missing, new"), as
  `library_tiles.dart` does, never as separate focus stops.
- Grids: the month cell is a button labelled "Tuesday 2 December, 3 episodes, 2 downloaded, 1
  missing". The week grid is exposed as a table (row header: show; column header: day) with
  semantics for each cell; a "list view" toggle is a first-class alternative, not hidden.
- 200% text: rows and tiles size from the scaled text; at 200% the month cell drops from posters to
  dots with counts and the week grid to two visible columns; the stat tiles stack. The existing
  large-text widget tests are the template.
- Touch targets 48 dp; the 4 dp left edge and ribbons are not targets.
- Charts have a text summary ("Downloaded 86 of 101 aired in 14 days") and a table toggle; colour is
  never the only difference (solid versus outline).
- Reduced motion (1.7). Poster and screencap images are decorative (`excludeFromSemantics`, as now)
  because the title is read next to them.

Performance: library of 1,500 series scrolls on lazily built items with heights from text size (as
today); the New computation (2.8) is per refresh and incremental; stats come from the cached table
(3.4); a dashboard block that is slow does not hold up the others.

Testing (per the 2026-12-01 decision: no per-PR screenshots, one light and dark visual pass of all
screens before the next release, T168):

- Unit tests: state colour tokens (contrast of every ink and fill against its surfaces is asserted
  in a test, so a later palette edit cannot silently fail 4.5:1); the New and Caught-up rules over
  fixtures (a table of episodes and `seenAt` to expected result); stats bucketing east and west of UTC.
- Widget tests: each new widget at 100% and 200% text, with a semantics tree assertion for its
  label; reduced-motion on.
- Contract tests: every new endpoint parameter against the three Sonarr fixture sets.
- No golden images, to avoid the maintenance cost and false failures between Flutter versions. The
  one visual pass before the release covers light, dark and true black on a phone and a tablet.
  The three HTML mockups in this folder are the reference for that pass.

## 6. Slicing plan

Each slice is one pull request that a single builder can finish, with its tests, and leaves the app
working. Order and dependencies:

```
1 tokens --+--> 2 artwork --+--> 4 dashboard ----+--> 6 stats
           |                |                    |
           +--> 3 home -----+--> 5 calendar      +--> 7 new/caught-up --> 8 discovery
```

1. Design tokens and state colours. `ArrStateColors` theme extension and guide surface tokens in
   `packages/ui`; `StateAppearance` reads them (`state_appearance.dart`); a shared `StateRibbon`,
   `StateChip`, `SegmentedProgress` widget. Dynamic colour untouched. Depends on nothing.
   - Accept: every library, queue, calendar and detail place that shows a state uses the new
     colours with icon and word; light, dark and true black; a test asserts contrast for every pair;
     200% text still lays out. `ui.md` amended (scrim exception, state hues), a line added to
     `decisions.md`.
2. Artwork pipeline. `MediaImageType.clearLogo` and `screenshot`; Sonarr adapters parse them; an
   `EpisodeThumb` widget (screencap, else poster crop 16:9, else letter tile); `ArtworkPoster`'s
   placeholder replaced by the letter tile; episode rows, queue rows, history rows and calendar rows use
   thumbnails; `includeImages` or `includeEpisodeImages` added where missing. Depends on 1.
   - Accept: no list in the Sonarr flows shows the generic icon when any artwork exists; 200-episode
     series loads only visible thumbnails (a widget test counts requests); fixtures for the three
     versions; the public-artwork setting still gates remote URLs.
3. Home service picker. Channel tiles with live chips; long press to settings; the old sections
   reduced to the rail and the attention line. Original tile glyphs and colours (section 4). Depends
   on 1.
   - Accept: one tile per enabled instance; one unreachable instance does not block others; a tile's
     chips match queue, wanted and new counts of a fixture; TalkBack reads each tile as one label;
     disabled instances show no tile.
4. Sonarr dashboard. Route from the tile, "Now and next" rail, week stat tiles (numbers only, the
   chart arrives in 6), links to Missing and Downloading. Depends on 2 and 3.
   - Accept: each block loads and fails alone; the "Now" marker rule is unit-tested at slot edges;
     no new polling.
5. Calendar month and week guide grids. Month cell posters or dots, selected-day stats strip; week
   grid with sticky show column and day header; agenda restyled; range fetch with prefetch. Depends
   on 2 (thumbs) and 3 (route).
   - Accept: the owner's "real calendar" holds: month and week are grids; at 200% text there is no
     overflow; daily shows collapse; the per-day aired, downloaded, missing numbers match the fixture;
     calendar-day tests east and west of UTC still pass.
6. Stats. `daily_counts` table and migration, incremental refresh, Stats screen (per day, per
   week, storage, library mix), dashboard tiles gain the mini chart. Depends on 4.
   - Accept: a 90-day fixture produces the expected buckets in three time zones; the chart has a
     text summary and table toggle; first open with a 90-day window under 3 s on a LAN fixture
     server (a timing test with a fake client, not wall clock); no raw history is stored.
7. New-episode markers and "caught up". `lastSeenAt` table and migration, the rules of 2.8, badge on
   poster, row and dashboard shelf, library "New" filter and sort, "Mark all as seen". Depends on 2
   and 4.
   - Accept: the rule table in 2.8 is a unit test; opening a series clears its marker; a show added
     today is New until opened; backup export does not include seen state unless chosen; the
     detail page reads the same truth as the shelf.
8. Discovery. "Missed it?" shelf and Discover sections from Seerr filtered by the library, with
   genre and network chips, "Because you have X", the add form and the request path; read-only
   import list view. No new hosts. Depends on 1 and 2 (7 optional, for "because you have").
   - Accept: with no Seerr linked the shelf is absent and search still works; titles already in the
     library are hidden or marked; add and request paths pass the existing allow-list contract tests.

Series page and episode page restyling (2.4, 2.5) ride in slice 2 (thumbnails, hero) and slice 1
(colours); if that is too much for one builder, split a "series page" slice between 2 and 4.

## 7. Questions for the owner

1. Real logos or original tiles? Recommendation: original tiles (colour and glyph), because the
   Servarr logos have no stated licence and F-Droid needs free assets. Swap in the real ones only
   after the projects say yes.
2. Is "New" acceptable as "arrived since I last opened this show", given Sonarr does not know what
   you watched? Recommendation: yes; it needs no media server. A Jellyfin or Plex link would give true
   "watched" but is out of scope for 1.0.
3. Do you run Seerr, and should discovery start there? Recommendation: yes, Phase A on Seerr only,
   no new hosts.
4. Do you want a direct source (TMDb with your own key, or Trakt) for discovery if Seerr is not
   enough? That needs a spec change to SC-007 (a new host; FR-071, no analytics or tracking, is not affected by a data-source call). A per-source opt-in.
   Recommendation: not now; revisit after living with Seerr discovery for two weeks.
5. State colours are fixed and do not follow dynamic colour (wallpaper). Recommendation: keep them
   fixed; dynamic colour still themes everything else. Is that fine?
6. Should Missing (red) and Needs attention (amber) stay separate? Recommendation: yes. Red means "go
   find it", amber means "something I started is stuck".
7. Dark first, but the default theme setting is "system". Should the default become dark?
   Recommendation: leave it on system; the guide look works in light, only moodier in dark.
8. Order of work: the slices run 1 to 8 as drawn. Should the calendar (5) come before the dashboard
   (4)? Recommendation: keep 4 before 5, because "now and next" is the first thing you see after
   Home, but swap if the calendar bothers you more.
