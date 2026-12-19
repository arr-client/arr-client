---
date: 2026-12-19
title: "The poster rail, poster card, typographic tile and read stamp are shared widgets in packages/ui, not wired into any screen yet (discovery-first slice 4)"
---

Home, Discover and the title pages of the discovery-first direction all need the same rail of posters, so the widgets are built once, in `packages/ui`, before any screen uses them.

- **`PosterRail`** is a horizontal `ListView.builder` with a fixed `itemExtent`, so only the posters near the screen are built (proved with `skipOffstage: false` built counts). It is a labelled container ("Recently added, 12 titles"), its heading is a heading, and "See all" is a separate button of at least 48 dp spoken as "See all Recently added". The rail height follows the text scale (two title lines, three from 200%), so text grows the row and is never clipped. Posters are 104 dp wide, 128 from 600 dp, so a part of the next poster peeks at 320 dp.
- **No snapping.** The task asked for snap and peek; the direction (section 6.4) says rails scroll freely with platform physics and no snapping carousels. The direction wins: peek is kept, snapping is not built, and the design document is unchanged.
- **`PosterCard`** is one button read as title, state in words, reason, then place ("The Bear, In library, New episode tonight, 3 of 12"). The picture is excluded from semantics. The corner chip always has an icon, and its word from 104 dp; below that the word is still in the spoken label. The chip is light text on the dark scrim in every theme, so it reads on any picture.
- **Typographic tile.** `ArtworkPlaceholder` gains `typographic` and `detail`: title in bold `titleMedium` up to four lines, detail in `labelSmall`, a 2 dp accent bar at the top, scaled down (never clipped) when it does not fit. Below 64 dp it keeps its initials. The default placeholder is unchanged, so every existing screen looks the same. `ArtworkPoster` uses it for artwork off, a loader that gives no picture, and a picture that fails. The tile does not follow the text scale because the same words are under the poster at full size.
- **Artwork off asks for nothing.** With no loader, or a loader that gives no picture, no image provider is created. Pictures are decoded at the shown size in 64 px steps (`ResizeImage`), as before.
- **Motion.** Pictures fade in over 150 ms, and not at all when `MediaQuery.disableAnimationsOf` is true.
- **`ReadStamp`** is the dim 6 dp dot and "Read at 20:04" in the stamp style, with the day when the read was not today. Its spoken label is "Last read at 20:04"; it is not a live region and has no colour, icon or banner.
- **Not wired.** No screen uses the widgets yet; slices 6, 9 and 10 do. Old widgets (`StaleNotice`, `DashboardRail`) stay until then.
- **Not run.** Nothing was looked at on a device or with TalkBack (a release check step is added, to be run once a screen shows a rail).
