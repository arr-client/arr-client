# Discovery first: what to watch tonight, not tech support

Status: direction for builders, agreed by the owner's words of 2026-12-19 (see
[the decision](../decisions/2026-12-19-discovery-first.md)). Nothing here is built yet. It replaces the
"Home is a grid of service tiles" idea of [sonarr-ux-direction.md](sonarr-ux-direction.md) and
[service-tiles.md](service-tiles.md) as the first thing the app shows. The state colours of
[state-colours.md](state-colours.md), the artwork rules of [artwork.md](artwork.md) and the
[UI standard](../standards/ui.md) still hold, with the changes named below. What the app does about
trouble (stalled torrents, failed imports, health) is in [alert-inventory.md](alert-inventory.md).

## 0. What the owner said, and what it means

> work on the graphics.. the ui is gross.. get inspiration from netflix and other online content
> providers.. it should look engaging.. all the 'alerts' need to stop.. the app should allow users to
> find new content, figure out what to watch for the night.. not be tech support because a torrent has
> stalled..

| Owner said | Design answer |
|---|---|
| The UI is gross, look at Netflix and other content apps | Home becomes a scrolling feed of poster rails under a hero banner, on a dark cinematic surface. Artwork leads, words are few, chrome is quiet. |
| It should look engaging | Big backdrops, posters at real size, a title treatment (the show's clearlogo when there is one), one clear action per title. |
| All the alerts need to stop | The Needs attention band, health and disk sections, warning counts on tiles and trouble notifications leave the main flow. Trouble lives in one quiet Service health page, reached from Settings. Only "you must act to continue" stays (signed out). |
| Find new content | Discover is a first-class tab: trending, popular, upcoming, by genre, "because you have", with Add or Request one tap away. |
| Figure out what to watch tonight | A "Tonight" hero and a picker built only from what the servers really know: what airs or releases today, what arrived recently, what is in the library and has a file. |
| Not tech support because a torrent stalled | Downloads are not on Home. Activity stays as a tab for whoever goes looking, with no counts shouting at you. |

The 90s TV guide ideas of the earlier direction (Now and Next, a real calendar grid, one loud accent
on a dark ground) are kept where they serve choosing what to watch: "Airing tonight" is the guide's
"Now", the calendar keeps its week grid, and the accent stays the guide yellow.

## 1. What the servers can and cannot tell us

The "tonight" ideas must use real data only. Nothing here invents a watch history.

| Question | Can we answer it? | From |
|---|---|---|
| What airs tonight / this week | Yes | Sonarr `calendar` (episodes, with screenshots), Radarr `calendar` (cinema, digital and physical release dates). Already read by `calendarEventsProvider` and `upcomingRange` in `features/calendar`. |
| What arrived recently (new to the library, has a file) | Yes | `recentlyAddedProvider` / `importedOnProvider` (Sonarr and Radarr history of imports, `ImportedItem` with images). Used today by `RecentlyAddedSection` and `NewForYouBlock`. |
| Which caught-up series have a new episode | Yes, as "new to you in this app" | The New marker (`NewMarker`, `seen_series.dart`), which counts episodes imported since the user last opened the series. It is not a watch state. |
| What is trending, popular, upcoming, by genre, network or studio | Yes, with Seerr (or Jellyseerr / Overseerr) | `DiscoveryCategory` (trending, popular, upcoming) and `DiscoveryFacet` in the Seerr module; `discoverShelfProvider` in `features/discover`. |
| Titles like ones you have | Yes | `DiscoveryShelfKind.becauseYouHave` seeded from the library; Seerr `similar` and `recommendations`. |
| What the user has watched, what is half-watched, "Continue watching" | **No.** | Sonarr, Radarr and Seerr do not know. That lives in Plex, Jellyfin or Emby, which the app does not talk to. `DiscoveryShelfKind.becauseYouWatched` returns nothing today and must stay hidden. |
| Unwatched backlog | **No**, only "downloaded and never opened in this app" | We can say "in your library with a file, added in the last N days". We must not call that "unwatched". |
| Leaving soon | **No.** | No service in the app removes media on a schedule. Leave the rail out. |
| Ratings | Partly | Sonarr and Radarr give `ratings` on series and movies (already in the core `Series` and `Movie` models), so a library title page can show its rating. The Seerr module reads no rating today: the recorded Seerr answers carry `voteAverage`, but no adapter field, model field or slice adds it, so Seerr titles show no rating and nothing is ordered by rating. Seerr shelves keep the order Seerr gives; the Tonight picker orders by its reasons and dates (section 5). |

So "Continue watching" becomes **Next up**: the next episode that has aired, or airs tonight, of a
series the user follows (monitored), with its screenshot, and recently downloaded episodes of series
the user opened in the app in the last weeks. Its wording says what it is: "New episodes" and "Airing
tonight", never "Continue watching".

## 2. Home: the Tonight feed

Home stops being a choice between Services and Overview (`HomeBody`, `HomeView`). It is one feed,
top to bottom:

1. **Hero banner**: tonight's best pick (section 5), full width, 16:9 backdrop (fanart for
   Sonarr and Radarr, `backdrop` for Seerr), a dark scrim at the bottom, the clearlogo or the title in
   the display style, one line of why ("New episode tonight at 20:30", "Downloaded today",
   "Trending this week"), and one primary button (section 4). A second, quieter "More picks" opens
   the Tonight picker. No auto-advancing carousel: one pick, changed by pull to refresh or the picker.
2. **Rails**, each a horizontally scrolling row of posters (2:3) or stills (16:9), with a heading
   that is a button to the full list ("See all"). Shown only when it has items; an empty rail is left
   out, not shown with a "nothing here" line. Order:
   - **Next up**: aired or airing-tonight episodes of followed series, newest first (stills).
   - **New and upcoming this week**: calendar of the next 7 days, episodes and movie releases
     (stills with a day label: "Tonight", "Thu", "Sat 12").
   - **Recently added**: imports of the last 14 days, posters, with the New marker.
   - **Trending** and **Popular** (Seerr): posters with a small in-library mark.
   - **Because you have X**: Seerr recommendations seeded from a recent library title.
   - **By genre**: one rail per top genre of the library (two or three rails at most), from Seerr
     genre facets when Seerr is linked, otherwise from the library's own `genres`.
   - **In your library, not opened yet**: library titles with a file, added in the last 30 days, that
     the user has not opened in the app (the same "seen" store as the New marker). Optional; only
     if it is not empty.
3. **Your services**: a quiet strip at the very bottom: small service marks (`ServiceMark`) with
   the instance name, one row that scrolls sideways, no counts, no colours other than a single dim
   dot when a service cannot be reached (section 7). Tapping opens the service page as today. The
   service page itself is kept; its trouble blocks move to Service health.

Every rail item opens the rich title page (section 4): a series, a movie, an episode's series page
scrolled to the episode, or a Seerr title page for titles not in the library.

What leaves Home: `AttentionBand`, `HealthSection`, `DiskSpaceSection`, `ActiveDownloadsSection`,
`DownloadedTodaySection` (its number moves to Statistics), `RequestsSection` for pending approvals
(moves to Discover > Requests, which already counts them), the `HomeView` switch and the warning
counts and status lines of `ServiceTile`. See the inventory for each.

At 320 dp a poster is 104 dp wide (three and a bit visible, so the row reads as scrollable), a still
is 240 dp. From 600 dp, posters are 128 dp and stills 288 dp. At 200% text and more, the poster
stays the same width and the title under it wraps to at most three lines, then ellipsis; the rail
row grows in height, it never clips text. The hero at 200% text keeps the image at 16:9 and puts
the logo, the reason line and the button **below** the image instead of over it, so nothing overlaps.

## 3. Discover as a first-class tab

The Discover destination exists today only when Seerr is linked (`Navigation.discoverTabs`), and the
per-instance Discover page (`features/discover/discover_page.dart`) hides under each Sonarr and
Radarr service page. Make Discover a bottom tab whenever any discovery source exists (Seerr, or
Sonarr / Radarr lookup through `discoverySourceProvider`):

- The Browse tab is the same rail layout as Home, without the personal rails: Trending, Popular
  movies, Popular series, Upcoming, then genres as large colour chips that open a full grid
  (`discover_facets.dart`), then networks and studios.
- Requests and Issues stay as tabs of Discover, as today.
- A title already in the library shows a small "In library" mark with icon and words, not a state
  colour.
- The search field moves to the top of Discover (search stays reachable from Home's app bar).

Reuse: `DiscoverCard` becomes the shared poster card; the shelf data (`discoverShelfProvider`,
`discoverFacetsProvider`, `discoverLibraryProvider`) and the Seerr controllers (`discover_controller.dart`)
stay; `DiscoverGrid` stays for "See all".

## 4. The rich title page

Today there are three detail pages that each draw their own header: the Sonarr series page
(`series_detail.dart`, `series_header_parts.dart`), the Radarr movie page (`movie_detail_header.dart`,
which already uses fanart) and the Seerr title page (`title_screen.dart`, `TitleBackdrop`). They get one
shared header from `packages/ui`:

- A backdrop as tall as 16:9 of the width, under a bottom scrim that goes to the page surface, so
  the page grows out of the picture. The clearlogo (Sonarr and Radarr give `clearlogo`) sits over
  the lower third, at most 60% of the width and 72 dp high; with no logo, the title in the display
  style. The poster is not repeated over the backdrop on phones.
- Under it, one fact line: year, runtime or seasons, the rating where the source has one (Sonarr and
  Radarr; not Seerr, section 1), genres (two at most).
- **One primary action**, filled, full width at 320 dp, chosen by state:
  - Not in the library, request service present: **Request** (Seerr), or **Requested** (disabled,
    with the status in words) when it is.
  - Not in the library, no request service: **Add to library** (Sonarr or Radarr).
  - In the library, missing: **Search for it**.
  - In the library, downloading: **Downloading, 43%** (not a button; a quiet progress line).
  - In the library, has the file: **Available** with a check icon and the quality (no action; the
    app does not play media).
  - Series with an episode tonight: **Airs tonight at 20:30**.
  Everything else (monitor, edit, interactive search, rename, files, history, delete) moves to the
  overflow menu or below the fold. State colour stays on the episode rows and the button's icon, with
  words.
- Then the overview (three lines, "More"), next episode or seasons, cast with photos (as
  `person_photo.dart` does), "More like this" rail (Seerr similar), and the technical facts last.

## 5. What should I watch tonight

A sheet opened from the hero's "More picks", and the pick shown in the hero. Candidates, each with
its reason as a short line, scored in this order, newest first within each group:

1. An episode of a followed series airing today (calendar) and already downloaded, or airing
   tonight: "New episode tonight".
2. An episode or movie imported in the last 48 hours: "Arrived today", "Arrived yesterday".
3. A series with a New marker (new episodes since you last opened it): "3 new episodes".
4. A movie released digitally this week that is in the library with a file.
5. A library title with a file added in the last 30 days and never opened in the app:
   "Added 12 days ago".

The picker shows up to 6 cards (backdrop, title, reason, the primary action), a "Movies / Series /
Both" filter and a "Something else" button that steps to the next candidate. If there is nothing,
it says so honestly ("Nothing new arrived this week") and offers Trending from Discover. It never
says "you haven't watched". Choices are not stored on a server; the last shown pick is kept in the
app's own preferences so the hero does not change on every open (it changes once a day, or on pull
to refresh).

## 6. Look: surfaces, type, colour, motion

### 6.1 Surfaces

Dark is the default design. Light stays available and derived. Tokens go in a new theme extension
`CinemaColors` in `packages/ui/lib/src/theme/`, registered by `ArrTheme`. Contrast ratios were
computed (WCAG 2.x).

| Token | Dark | True black | Role |
|---|---|---|---|
| `canvas` | `#0E0E11` | `#000000` | Screen, behind rails |
| `raised` | `#17171C` | `#0E0E11` | Cards, sheets, the services strip |
| `raisedHigh` | `#212128` | `#17171C` | Chips, focused card |
| `text` | `#F2F2F5` | same | Titles: 17.3:1 on canvas, 18.8:1 on black |
| `textMuted` | `#A3A3AD` | same | Reason lines, facts: 7.7:1 on canvas, 6.4:1 on `#212128` |
| `textDim` | `#8A8A94` | same | The "read at" stamp, the stale dot's word: 5.6:1 on canvas, 4.7:1 on `#212128` |
| `accent` | `#FFD23F` | same | One accent (the guide yellow, `onAir.accent`): focus ring, the hero button, the selected tab. 13.4:1 on canvas |
| `scrim` | black, 0 to 85% | same | Under text on artwork; text over artwork sits only on the 85% end |

`ArrTheme.dark` keeps building the Material `ColorScheme` (so components keep working), with
`surface`, `surfaceContainer*` and `primary` mapped to these values when dynamic colour is off. With
dynamic colour on, rails and the hero still use `CinemaColors`, so the cinematic look does not
depend on the wallpaper. True black (the existing `trueBlack` preference) swaps the column above.

### 6.2 Type

Keep Roboto (no new font asset, no licence work). Use the Material 3 scale with these roles:

| Role | Style | Where |
|---|---|---|
| Hero title (no logo) | `displaySmall`, weight 700 | Hero, title page |
| Rail heading | `titleLarge`, weight 600 | Above each rail |
| Card title | `titleSmall` | Under posters, 2 lines (3 at 200%+) |
| Reason / facts | `bodyMedium` in `textMuted` | Hero and picker lines |
| Stamp | `labelSmall` in `textDim` | "Read at 20:04" |

No uppercase tracked labels, no emoji, sentence case (the UI standard).

### 6.3 State colours, calmer

`ItemStateColors` stays the one palette (red missing, purple downloading, green downloaded, amber
partial, orange needs attention, blue unreleased, grey unmonitored, yellow on air) and keeps its
contrast. What changes is where and how loud:

- On posters and stills in rails: **no state colour at all**, except a small "In library" check or
  "Downloading" icon chip in the corner, with the word in its semantics label and, at 104 dp and
  up, visible. Missing items do not appear in discovery rails, so red is never on Home.
- On title pages and episode rows: the existing `StateAccent` and `StateBadge` with their words and
  icons, unchanged.
- The `needsAttention` orange and the `missing` red no longer colour any tile, band or count on
  Home, the services strip or the bottom bar.

### 6.4 Motion

- Platform page transitions (as today). The title page backdrop uses a shared-element (`Hero`)
  transition from the tapped poster when the poster is the same picture; otherwise a 200 ms fade.
- Rails scroll freely with platform physics; no snapping carousels, no auto-play, no parallax.
- Pictures fade in over 150 ms when they arrive (`ArtworkPoster` already shows a placeholder first).
- Everything above is off when `MediaQuery.disableAnimationsOf(context)` is true: no `Hero`, no fade,
  instant swaps. Tests cover both.

### 6.5 Artwork off

With third-party artwork off (`thirdPartyArtwork`), or when a picture fails, a tile must still look
designed: `ArtworkPlaceholder` grows into a **typographic tile**: the tile's colour from the
title (as today, from the container colours), the title set in `titleMedium` bold, left aligned,
up to four lines, with the year and kind under it in `labelSmall`, and a 2 dp accent bar at the
top. The hero with no backdrop uses the same treatment at full width, with the title in
`displaySmall`. Initials-only tiles are kept only below 64 dp.

## 7. Data that is old, loading or failed

The honesty rules of the repo still hold for **data** (never claim fresh data that is old, never hide
that a read failed, never show a made-up value). They do not need alert styling:

- **Old data**: a single dim dot (`textDim`, 6 dp) after the rail heading, with the words "Read at
  20:04" in `labelSmall` next to it. Its semantics label is "Last read at 20:04". No colour, no
  banner, no icon.
- **Loading**: skeleton posters (raised surface, no shimmer when reduced motion is on).
- **A rail whose service could not be read**: the rail is left out of Home. On the services strip,
  that service's mark gets the dim dot and "Not reachable" in `textDim` under it. On the service
  page, the existing `StateMessage` / `FailureMessage` keeps its wording but uses the quiet style
  (icon in `textMuted`, not `colorScheme.error`).
- **A service that cannot be reached, or whose certificate is untrusted or changed**: besides the
  dot in the strip, the Tonight feed has **one quiet line** at the top, in `bodyMedium` `textMuted`
  with a `cloud_off` icon in the same colour: "Sonarr is not reachable, so its shows are missing
  here" (or "Sonarr's certificate changed: review it", "Sonarr's certificate is not trusted"),
  which opens the service page (for a certificate, the certificate review). One line per service,
  at most two, then "and 2 more services". Not a live region, no fill, no border. This is what
  answers "why is Home empty".
- **Signed out** (key or sign-in refused): the one exception that stays visible on Home, as one row
  in the services strip with "Sign in again" (the user must act or nothing will load).

### 7.1 The trade, said plainly

Removing the Activity badge (alert-inventory A1) and the queue alerts box (A2), and turning an
unreachable or untrusted service into a dim dot, removes the only prompts the app gives today for a
download that is stuck as "Needs manual import" or "Import blocked", and for "why is Home empty".
That is deliberate: the owner asked for it. To make sure the owner is never left unable to find why
content is missing:

- **Inside Activity**, the queue **adds** a quiet **"Needs a look"** chip with the count as plain
  text (no fill, no colour, no live region), shown above the queue list when the count is above 0.
  No such chip exists today: the only way in is the Warning choice in the queue filter sheet
  (`QueueStatusFilter.warning` in `features/activity/queue/queue_controls.dart`), which has no count
  and no visible row. The new chip is built on that existing filter: tapping it applies
  `QueueStatusFilter.warning` (the set `QueueEffect.needsAttention` gives, the same set
  `queueAlertsProvider` counts, "Needs manual import" and "Import blocked" included), and its count is
  `queueAlertsProvider.count`, which already exists, so no core change is needed.
- **"Mark as seen" and "Show again"** move from the removed `_AlertsBar` to two text buttons in a
  quiet row at the top of the list while the "Needs a look" filter is on: "Mark these as seen"
  (with the existing confirm dialog) and, when some are marked, "Show N seen again". They call the
  existing `SeenAlertsController.markAll` and `showAgain`.
- **On the title page**, a downloading title whose queue entry needs attention says so in words in
  the quiet progress line ("Not moving: needs manual import"), which opens the queue entry.
- **On the Tonight feed**, the quiet "not reachable" line above.
- **In Service health**, everything the band showed.

Nothing pushes the owner to look; everything is one deliberate tap away.

## 8. Accessibility

- Each rail is a `Semantics` container labelled with its heading and count: "Recently added, 12
  titles". The heading is a heading (`header: true`) and a button that opens the full list.
- Each card is one button, read as title, then the reason or state in words, then the position:
  "The Bear, new episode tonight, 3 of 12". Pictures are excluded from semantics.
- Rails are `ListView.builder` with `addSemanticIndexes`, so TalkBack swipes card by card and can
  leave the rail with the heading navigation.
- Targets at least 48 dp; a poster card is larger anyway.
- 320 dp and 200% / 300% text: as section 2. Every new screen is checked with the shared helper in
  `packages/ui/lib/testing/accessibility.dart` (unchanged) at 1.0 to 3.0 in light, dark and true
  black.
- State is never colour alone (UI standard).

## 9. Performance

- Rails are lazy (`ListView.builder`, horizontal, fixed `itemExtent`); `DashboardRail`
  (`SingleChildScrollView` + `IntrinsicHeight`, builds every child) is replaced on Home and Discover.
- The Home feed is a `CustomScrollView` of slivers; a rail below the fold is not built and makes no
  read until it is near the viewport (the reads that already exist for the calendar and imports are
  shared and not duplicated).
- Pictures go through the existing artwork loader and cache (`packages/core/lib/src/artwork`), decoded
  at shown size (`ResizeImage`, 64 px steps); backdrops ask for the smallest sized file the server
  keeps (Sonarr and Radarr `fanart-360`/`-180` where present, TMDB `w780` for Seerr).
- Bounded requests: at most 20 items per rail on Home, one page of Seerr results per rail, at most
  three genre rails, no polling on Home (refresh on open, on pull and on return after 5 minutes).
  Home stops reading the download client and the queue at all.

## 10. What is reused, replaced or removed

| Piece | Fate |
|---|---|
| `ItemStateColors`, `ServiceStatusColors` | Kept; used less (section 6.3). |
| `ArrTheme` | Extended with `CinemaColors` and the type roles; dark default. |
| `ArtworkPoster`, `ArtworkThumbnail`, `ArtworkImageOf` | Kept, used by the new cards. |
| `ArtworkPlaceholder` | Grows into the typographic tile. |
| `NewMarker`, `NewItemsFact`, `seen_series.dart` | Kept; feed Next up, Recently added and the picker. |
| `StateBadge`, `StateAccent`, `ItemStateLines` | Kept on title pages and rows only. |
| `StaleNotice` | Replaced by the quiet dot and stamp (section 7), a new `ReadStamp` widget built in slice 4. |
| `CountBadge` | Kept (filter counts only). |
| Activity badge (`FrameBadge` in `app/navigation/shell.dart`) | Removed (alert-inventory A1). |
| `DashboardRail`, `DashboardCard` | Replaced on Home and Discover by `PosterRail` and `PosterCard`; may stay inside service pages. |
| `HomeBody` / `HomeView` switch, `HomeOverview` | Replaced by the Tonight feed. |
| `ServiceTiles` / `ServiceTile` grid | Replaced by the quiet services strip; `ServiceMark` kept. |
| `AttentionBand`, `attention_data.dart` | Moved to Service health (reached from Settings). |
| `HealthSection`, `DiskSpaceSection`, `ActiveDownloadsSection` | Moved to Service health / Activity. |
| `UpcomingSection`, `RecentlyAddedSection`, `NewForYouBlock` | Their data feeds the new rails; the list widgets go. |
| `DiscoverCard`, `discover_page.dart`, Seerr `discover_screen.dart` | Become rails in the Discover tab. |
| `TitleBackdrop` (Seerr) | Generalised into the shared title header. |
| Library grid and list (`library_tiles.dart`) | Kept; the grid tile drops the state line under the poster in favour of the corner chip. |

## 11. Slices

Each slice is one pull request, shippable on its own, with tests at 320 dp and 1.0 to 3.0 text in
dark, light and true black, no comments in code, and wording in ARB files.

| # | Slice | Likely files | Acceptance | Needs |
|---|---|---|---|---|
| 1 | **Service health page** | new `apps/arr_client/lib/features/status/service_health_screen.dart`; `features/settings/settings_screen.dart`; router; `app_en.arb` | Settings has "Service health", which shows what `AttentionBand`, `HealthSection` and `DiskSpaceSection` show today, in the quiet style. No change yet to Home. | none |
| 2 | **Quiet notifications** | `apps/arr_client/lib/app/background/**`, `features/settings/notifications/**`, preferences defaults, `app_en.arb` | Every kind is already off by default (alert-inventory section 7). The trouble kinds (download problems, server health, failed requests) move to a "Service health" group on the notification settings screen, below the content kinds. Their channels must become low importance (no sound, no heads-up), and Android never lowers the importance of a channel that already exists, while `createChannels` in `app/background/device_notifications.dart` sets no importance today. So: `ChannelText` gets an importance, `createChannels` passes it, and the three trouble kinds post to **one new channel id** `serviceHealth` (a new `NotificationChannelId` value, created with `Importance.low`), and a summary made only of those kinds uses it too; the content channels keep their ids and default importance. The old channels `downloadProblem`, `healthIssue` and `failedRequest` are **deleted** with `deleteNotificationChannel` when channels are created (foreground and background), so they do not linger in the system settings; any sound or vibration the owner set on them is lost on purpose, and the new channels start quiet. The subscriptions (on or off per service) are app data, not channel settings, and are kept. The content kinds are worded as content: "Imported" becomes "{title} is ready to watch" ("{title} was imported" for an album or a book), "Now available" stays. Tests: the channel list, the importance of each, the deletion of the three old ids, and that a trouble notice posts to the new id. | none |
| 3 | **Cinema tokens and type** | `packages/ui/lib/src/theme/arr_theme.dart`, new `cinema_colors.dart`, `ui.dart` exports, tests | `CinemaColors` registered in dark, light, true black; type roles; contrast tests for every text token pair. Existing screens look the same except darker surfaces. | none |
| 4 | **PosterRail, PosterCard, typographic tile, ReadStamp** | new `packages/ui/lib/src/widgets/poster_rail.dart`, `poster_card.dart`, `read_stamp.dart`; `artwork_placeholder.dart`; `ui.dart` exports; `packages/ui/lib/src/l10n/ui_en.arb` | Lazy horizontal rail with labelled semantics and "See all"; card with corner state chip; typographic tile with artwork off; `ReadStamp`, the quiet dim dot and "Read at 20:04" of section 7 (semantics "Last read at 20:04", not a live region). Widget tests for laziness, labels, 320 dp, 300% text, reduced motion. | 3 |
| 5 | **Quiet Home and Activity** | `features/home/home_overview.dart`, `home_body.dart`, `home_section.dart`, `attention_band.dart`, `health_section.dart`, `disk_space_section.dart`, `active_downloads_section.dart`, `services_section.dart`, `service_tiles.dart`, `service_tiles_data.dart`, `unreachable_offer.dart`; `app/screens/destination_screens.dart` (the banner); `app/navigation/shell.dart`; `features/activity/queue/queue_tab.dart`, `queue_controls.dart`, `queue_view_controller.dart`, `seen_alerts_controller.dart` (called, likely unchanged); `app_en.arb`. No core change: `queueAlertsProvider` already gives the count. | Home has no attention band, no banner, no health, disk or downloads sections, no warning counts or status colours on tiles; signed-out stays (alert-inventory H1 to H7, T1 to T9). The Activity badge and the queue alerts box (`_AlertsBar`) are gone (A1, A2). Activity **adds** the quiet "Needs a look" chip above the queue list when the count is above 0: its count is `queueAlertsProvider.count` and tapping it applies the existing `QueueStatusFilter.warning` of the filter sheet, the same set (`QueueEffect.needsAttention`, "Needs manual import" and "Import blocked" included). "Mark these as seen" and "Show N seen again" move to a quiet row at the top of the list while that filter is on (section 7.1). Tests prove each surface is gone, the chip's count equals the filtered list, the chip applies the filter, "Mark as seen" (with its confirm) and "Show again" still work from the new row, and the trouble is reachable from Service health. | 1 |
| 6 | **Tonight feed with rails** | `features/home/` (new `tonight_feed.dart`, `rails_data.dart`, `services_strip.dart`), `home_body.dart` (remove the `HomeView` switch); `app_en.arb` | Home is the feed of section 2 with the rails that have data, `ReadStamp` on old rails, the services strip at the bottom, the old views gone, and the quiet "not reachable" line at the top of the feed for an unreachable or untrusted-certificate service, with its reason, opening the service page or certificate review (section 7). Tests: an unreachable service leaves its rails out and shows the line; a reachable one shows no line. | 4, 5 |
| 7 | **Hero and Tonight picker** | new `features/home/tonight_pick.dart`, `tonight_sheet.dart`, logic in `packages/core` (pure, unit tested); `app_en.arb` | Hero shows the pick and its true reason; picker of section 5; nothing invented; stable per day. Logic mutation-tested. | 6 |
| 8 | **Shared title header** | new `packages/ui/lib/src/widgets/title_header.dart`, `ui.dart` exports; `sonarr .../series_header_parts.dart`, `radarr .../movie_detail_header.dart`, `seerr .../title_screen.dart`; `ui_en.arb`, `sonarr_en.arb`, `radarr_en.arb`, `seerr_en.arb` | Backdrop, logo or title, fact line, one state-aware primary action on all three pages; the rest in overflow; `Hero` transition, off with reduced motion. | 3, 4 (both edit `ui.dart` exports) |
| 9 | **Discover tab** | `app/navigation/destinations.dart`, `app/screens/destination_screens.dart`, `features/discover/**`, Seerr `discover_screen.dart`; `app_en.arb`, `seerr_en.arb` | Discover tab shows whenever a discovery source exists, as rails and genre chips; per-instance Discover pages reuse it. | 4, 5 (both edit `destination_screens.dart`) |
| 10 | **Calm library and title rows** | `features/library/library_tiles.dart`, `library_notices.dart`, `packages/ui/lib/src/widgets/state_badge.dart`, `stale_notice.dart`, `failure_message.dart`, `state_scaffold.dart`; `app_en.arb`, `ui_en.arb` | Grid tiles use the corner chip; stale data uses `ReadStamp`; failures use the quiet style. Words and icons kept. | 4 (uses `ReadStamp`) |

Waves, where the slices of one wave touch no file in common, with **one exception: the ARB files**
(`apps/arr_client/lib/src/l10n/app_en.arb`, `packages/ui/lib/src/l10n/ui_en.arb` and the module ARBs).
Several slices of one wave add strings to the same ARB; that is allowed as an **additive merge**:
each slice only adds new keys (with their `@` descriptions) and never renames, reorders, reformats
or deletes existing keys (a slice that removes a surface leaves its now-unused keys for a later
cleanup); before the final push a builder merges `origin/main`, resolves an ARB conflict by keeping
both sides' new keys, runs `.github/scripts/codegen.sh` again, and `check_repo.py` must report no
duplicate key. Every slice that adds strings lists its ARB files above.

1. **1, 2, 3** at once.
2. **4** (after 3) and **5** (after 1) at once.
3. **6, 8, 9, 10** at once (6 and 9 after 4 and 5, 8 and 10 after 4). 6 owns `features/home/`; 9 owns
   `app/navigation/destinations.dart`, `app/screens/destination_screens.dart` (5 has finished with
   its banner by then), `features/discover/` and Seerr `discover_screen.dart`; 8 owns
   `title_header.dart`, `ui.dart` and the three title pages; 10 owns the library and the shared
   state widgets.
4. **7** after 6.

## 12. Open questions for the owner

1. Should Home be only the Tonight feed (the Services and Overview switch removed, services as a
   strip at the bottom)? Recommended: yes.
2. Should the app open in dark even when the phone is in light mode (light still choosable in
   Settings)? Recommended: yes.
3. All notification kinds are off until you turn them on. Should the app also switch off any trouble
   kinds you did turn on (download problems, server health, failed requests) when this ships, once,
   so they stop without you having to find the switches? Recommended: yes.
