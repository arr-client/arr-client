---
date: 2026-12-24
title: "An artist's albums open as a wall of covers with a corner badge (discovery-first, #833)"
---

The albums of a Lidarr artist were rows with a switch and a search button each until the user chose covers, and the cover tile carried a coloured side bar, a state line and a bar on every cover. This changes the albums part of the artist page only; the library, Home, Activity and the other services are not touched.

- **Default.** A profile that never chose between rows and covers now sees the wall. A saved choice of rows is kept as it was: the stored value is read as before and only the answer for "nothing stored" changed (`PreferencesRepository.albumsLayout` and its scope answer covers; the books layout still answers rows). While the stored choice is being read, and when it cannot be read, the wall shows.
- **Tile.** The square cover, a round badge in the top corner (28 dp, the scrim of the cover chips, the icon in the dark palette of `ItemStateColors`: red missing, purple downloading, green downloaded, amber partly downloaded) with the state word as its tooltip, then the title and the year. The tracks bar shows on a partly downloaded cover only. The coloured side bar and the secondary types line are gone from the tile; the spoken label still names the type, year, state and tracks.
- **Word under the cover.** At 130% text and above the state word and icon are written under the year, as the state-colours document asks for small pictures. Below 130% the badge is icon only, so the smallest cover (130 dp wide, 320 dp screen) is covered by less than 6% of its area by the badge.
- **Search and Monitor.** A long press on the cover and the round menu button in the other corner open the same menu. The button looks as small as the badge but keeps a 48 dp hit area. A saved copy of the artist disables both and the page keeps its saved-data notice.
- **Not changed.** The grouping by type, the filter chips with their counts, the lazy grid and one column at large text stay; missing and unmonitored albums are not hidden. No new read or write, no path editing, no new colour, no allow-list change. The tile does not reuse `StateCornerChip` or `TileFrame` of the app library: they live in the app and the module cannot import them, so the badge is a small widget of the module built from the same shared tokens.
- **Not run.** Widget tests on fakes at 320 dp from 100% to 300% text in light, dark and true black, with artwork off and the lazy grid; nothing on a phone, with TalkBack or against a real Lidarr. The device checklist has two unticked steps.
