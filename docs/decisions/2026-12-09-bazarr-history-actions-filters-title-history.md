---
date: 2026-12-09
title: "Bazarr history shows the action, tags and filters, and a title's own history (#546)"
---

## Decision

The subtitle history reads three more fields of Bazarr's `GET {movies,episodes}/history` records: `action`, `blacklisted` and `upgradable`. No new request is made for the list and no table is added.

- `action` is a number. It maps to Deleted (0), Downloaded (1), Downloaded by hand (2), Upgraded (3), Uploaded (4), Synchronized (5) and Translated (6). Any other value, a missing one or one that is not a whole number reads Other, and the row still shows Bazarr's own `description`. The numbers are the ones of Bazarr's source as I know it; the recorded fixtures of 1.5.0 hold actions 1 and 2, and 1.6.2 holds 0, 1, 2 and 5. 3, 4 and 6 are not in any recording and were not seen on a real server, and no row was compared with the wording Bazarr's own screen uses. They stay unverified until a real round (#554) sees them.
- Each event is a tile coloured by the shared `ItemStateColors` (downloaded kinds green, upgraded purple, synchronized and translated blue, deleted red, other grey), with a badge that has an icon and the words, so colour is never the only signal. Blacklisted (red, block icon) and Can be upgraded (orange) are separate badges. A screen reader hears the states first, then the title and the facts.
- Filters by action (chips), language and provider (menus) apply to the events already loaded, in memory. Options are those present in the loaded events. Nothing is asked of the server for a filter, and "Show more" still pages the unfiltered list; when nothing loaded matches the tab says so and that older events may. Filters reset when switching between movies and episodes.
- The title screen of a movie or episode reads its last ten events with `GET movies/history?radarrid=` or `GET episodes/history?episodeid=` (`start=0&length=10`) and keeps only events whose ids are the title's, in case a server ignores the filter. A series has none (Bazarr has no series history). A failure shows one line and leaves the rest of the screen alone. Refreshing the screen reads it again.
- The time stays Bazarr's text; nothing is parsed from it.
- `SubtitleProvider` gained `titleHistory(media)`. The test allow-list admits the two history reads with exactly those filter keys.

## Not done

- The figures strip from `history/stats` (optional in the story) is left out. It would be another read and a chart for little use.
- The `radarrid` and `episodeid` history filters were read in Bazarr's source and checked against the request shape in contract tests; they were not run against a real Bazarr.

## Consequences

Parity rows for history in `docs/product/bazarr-parity.md` (PR #555, not on main yet) move from Missing to Done for badges, tags, filters and the title's history; the statistics row stays Missing.
