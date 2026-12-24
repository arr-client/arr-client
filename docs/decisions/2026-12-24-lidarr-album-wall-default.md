---
date: 2026-12-24
title: "The wall of album covers is calm: a corner badge, title and year (discovery-first, #833)"
---

The wall of covers is the default view of an artist's albums (decided with the artist page, #849). Its tile still carried a coloured side bar, a state line and a tracks bar on every cover. This changes the cover tile only (`album_covers.dart`); the default, the layout choice, the list rows, the library, Home and the album page are not touched.

- **Tile.** The square cover, a round badge in the top corner (28 dp, the scrim of the cover chips, the icon in the dark palette of `ItemStateColors`: red missing, purple downloading, green downloaded, amber partly downloaded) with the state word as its tooltip, then the title and the year. The coloured side bar, the secondary types line and the state line under the cover are gone from the tile; the spoken label still names the type, year, state and tracks.
- **Bar.** The tracks bar shows on a partly downloaded cover only.
- **Word under the cover.** At 130% text and above the state word and icon are written under the year, as the state-colours document asks for small pictures. Below 130% the badge is icon only, so the smallest cover (130 dp wide, 320 dp screen) is covered by less than 6% of its area by the badge.
- **Search and Monitor.** A long press on the cover and the round menu button in the other corner open the same menu. The button looks as small as the badge but keeps a 48 dp hit area. A saved copy of the artist disables both and the page keeps its saved-data notice.
- **Not changed.** The grouping by type, the filter chips with their counts, the lazy grid and one column at large text stay; missing and unmonitored albums are not hidden. No new read or write, no path editing, no new colour, no allow-list change. The tile does not reuse `StateCornerChip` or `TileFrame` of the app library: they live in the app and the module cannot import them, so the badge is a small widget of the module built from the same shared tokens.
- **Not run.** Widget tests on fakes at 320 dp from 100% to 300% text in light, dark and true black, with artwork off and the lazy grid; nothing on a phone, with TalkBack or against a real Lidarr. The device checklist has two unticked steps.
