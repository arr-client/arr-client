# Item state colours

One source of truth: `ItemStateColors` (a `ThemeExtension` set by `ArrTheme`,
`packages/ui/lib/src/theme/item_state_colors.dart`). Every surface asks
`state.tone(context)` or wraps a row in `StateAccent`; none picks its own colour.

`ServiceStatusColors` (status, system and import screens, service tiles) is a view over the same
palette and holds no colour: connected is Downloaded (green), warning is Needs attention (orange),
problem and unauthorised are Missing (red; the lock icon and the word say which), neutral is Unmonitored
(grey). The same meaning has the same hue on every screen. True black reuses the dark tones.
`packages/ui/test/theme/service_status_colors_test.dart` pins this in light, dark and true black.
`packages/ui/test/theme/item_state_colors_test.dart` pins the hue of every accent (red, purple, green,
amber, orange, blue-grey, yellow, and grey as low saturation) within 8 degrees in each theme, so a
recoloured state fails a test. The calendar markers read the tones through `ItemStateColors.ofContext`.

The colour only helps. A state is never told by colour alone: it always has the icon and the word, but
the word is not always written on screen.

Where a row or card has a picture (episode cards on Calendar, Home, Wanted and the season list, the
Sonarr and Radarr dashboard cards, queue rows with a thumbnail), the state is the tinted row or card, the
edge bar and a round `StateBadge` (the state's icon in its colours) on the corner of the picture. The
badge says the state word to a screen reader (`Semantics` label, or the row's own label, which always
contains it) and as its tooltip. The word is written as a visible chip (`ItemStateLine`, `StatusChip`)
only where colour and icon could be read two ways: Needs attention, Partly downloaded, Unmonitored,
Unreleased (Not yet aired) and On air now (`ItemStateWord.needsWord`, `CalendarStatus.needsWord`). Downloaded
(green), Missing (red) and Downloading (purple) have no footer word. A Sonarr season row also writes the
word Grabbed (it shares the purple of Downloading) and writes every word at 130% text and above, where the
badge would cover the small picture. The badge also shows its word as a tooltip on long press or hover. Rows and cards without a
picture, library rows and detail headers still write the word.

Earlier rule: every surface showed the icon and the word. Changed on the owner's request that the green
card already says Downloaded and that the footer pads the card (decisions.md, 2026-12-06).

The tones are fixed, not taken from the dynamic colour scheme, so that red,
purple and green always mean missing, downloading and downloaded.

Each state has a `container` (the tint behind a row or chip), an `onContainer`
(text) and an `accent` (edge bar and icon). Ratios are WCAG contrast; the test
`packages/ui/test/theme/item_state_colors_test.dart` requires onContainer, accent,
and the theme's default text (`onSurface`, `onSurfaceVariant`) to reach 4.5:1 on
the container, and the accent 3:1 on the page, in light, dark and true black.

| State | Colour | Icon | Light container / on / accent | Dark container / on / accent | Ratios on / accent (light, dark) |
|---|---|---|---|---|---|
| Missing | red | `error_outline` | `#FFDAD6` / `#410002` / `#BA1A1A` | `#5C1A17` / `#FFDAD6` / `#FFB4AB` | 13.3 / 5.0, 10.1 / 7.7 |
| Downloading | purple | `downloading` | `#EADDFF` / `#21005D` / `#6750A4` | `#3F2A6B` / `#EADDFF` / `#CFBCFF` | 13.3 / 5.0, 9.3 / 7.0 |
| Downloaded | green | `check_circle` | `#C8EFCB` / `#00210B` / `#1B6B2A` | `#0F3D1A` / `#B7F2B8` / `#7FD98A` | 13.6 / 5.2, 9.6 / 7.2 |
| Partly downloaded | amber | `incomplete_circle` | `#FFE2A6` / `#261A00` / `#7A5900` | `#4A3500` / `#FFDF9E` / `#F2BE4C` | 13.6 / 5.1, 9.1 / 6.8 |
| Needs attention | orange | `warning_amber` | `#FFDCC2` / `#2E1500` / `#A23F00` | `#5A2A00` / `#FFDCC2` / `#FFB77C` | 13.3 / 5.0, 9.2 / 7.0 |
| Unreleased | blue-grey | `schedule` | `#D6E4F5` / `#0F1D2A` / `#456179` | `#2A3744` / `#D3E4F8` / `#9FBAD6` | 13.2 / 5.0, 9.4 / 6.1 |
| Unmonitored | grey | `bookmark_border` | `#E3E3E3` / `#1B1B1B` / `#5F6368` | `#3A3A3A` / `#E3E3E3` / `#A8ABAF` | 13.4 / 4.7, 8.9 / 4.9 |
| On air now (calendar only) | yellow | `live_tv` | `#FFF0A0` / `#221B00` / `#6B5500` | `#4A4000` / `#FFF0A0` / `#FFD23F` | 14.9 / 6.2, 9.0 / 7.2 |

On air now is not an `ItemState`: it belongs to an episode in the calendar between its air time and the
end of its runtime (`CalendarStatus`, `packages/core`), so it is a tone of `ItemStateColors` (`onAir`)
and has no library meaning. It is the "Now" marker of the design direction.

## Where it is used

- Compact date line: `formatCompactWhen` (packages/ui) writes "Today 12:00", "Tomorrow 12:00", "Yesterday",
  "Tue 12:00" for the 2nd to 6th day ahead, "Fri 4" for the 2nd to 6th day back, "Tue 8 Dec" beyond that and
  "8 Dec 2027" in another year (relative words and the six day window win over the year); the time for days 0 to 6
  ahead, never for a past day. The first weekday setting does not change it. The
  spoken form is the full date.
- Library list rows and grid cards: tinted background, bar along the start
  edge, icon and word.
- qBittorrent Torrents board (`packages/modules/qbittorrent`, `torrent_look.dart`): downloading and getting metadata are Downloading (purple), completed, completed but paused, stopped or queued, and seeding are Downloaded (green), error and missing files are Missing (red), stalled, queued, paused and stopped are Needs attention (orange), checking, allocating, moving and a state the app does not know are Unmonitored (grey); every row has the badge icon and the state word, and the summary chips (Downloading, Completed, Paused or stopped, Stalled, Error) use the same tones.
- Seerr requests (`packages/modules/seerr`, `request_look.dart`): the request list rows are tinted cards with the bar and a `StateChip`; Discover tiles and the title page use the same chip for the standard and the 4K version. Waiting for approval is Needs attention (orange), Approved is Downloading (purple); it reads Approved, being fetched, with a bar, only when the server lists a download of the request, Available and Completed are Downloaded (green), Partly available is Partly downloaded (amber), Declined and Failed are Missing (red), Removed, Blocklisted and Status unknown are Unmonitored (grey). The word is always written.
- Detail headers (`ItemStateLine`): a chip in the state's colours.
- Radarr service page: the upcoming release cards, the stat tiles and the week bar use the state of the release (Downloaded, Downloading, Needs attention, Unreleased, Unmonitored, Missing); a wanted movie whose release day has not come is Unreleased, not Missing. Needs attention lists the downloads that `QueueEffect` marks as needing attention and the count of health errors (Missing red).
- Radarr movie header status chip: To be announced and Announced are Unreleased (blue-grey), In cinemas is the on-air yellow, Released is grey, Deleted is red; a Missing movie also shows the red Missing line (`ItemStateLine`) in its file section.
- Sonarr: season rows (state from the server's episode counts; Downloading when
  any of its episodes is, as transfers win for a series), episode rows.
  An unaired episode is Unreleased (blue-grey), an unmonitored one grey.
- Wanted list, calendar and Home upcoming rows, and imports: by the item's state
  (imports are Downloaded). A Sonarr episode in the calendar and on Home has one of Sonarr's six calendar
  statuses instead (Downloaded, Downloading, Unmonitored, On air now, Missing, Not yet aired), in this
  order of precedence: a file, a download, not being monitored, the slot, aired without a file, not
  aired. The legend of the calendar explains them.
- Queue rows and Home active downloads: one rule with the library rows,
  `QueueEffect` (packages/core): a transfer is Downloading (purple) whatever its
  severity; Needs attention (orange) only for import blocked, failed, failing, or
  a pending import with a warning or error; unknown severity is not trouble. An
  entry with no effect (pending import, imported) is done transferring and shows
  Downloaded (green), and an ignored one grey.
- History events: imported green, grabbed purple, failed red, ignored grey;
  renamed, deleted and other events carry no state colour.

## New and caught up

`NewMarker` (packages/ui) is not a state: it uses the theme's tertiary container pair, with the
`fiber_new` icon and the word New (with the count on a series), and says "2 new episodes" to a
screen reader. A series that is Downloaded with nothing new reads "Caught up" in the Downloaded
colours (`ItemStateLine(caughtUp: true)`).

## Known gaps

- Episode rows show no download progress: the library item carries no queue
  progress. The queue rows show it.
