---
date: 2026-12-24
title: "An author's books open as a shelf of covers with the state in a corner (discovery-first, #840)"
---

The books of an author opened as rows (a small cover, a state line, a monitor switch and a search button each), the first impression the owner asked to replace with a bookshop (`docs/design/discovery-first.md`). This changes the Readarr author page only.

- **Default.** `BooksLayoutController.build` returns covers, and `PreferencesRepository.booksLayout` (and its scope) answers covers when nothing was saved for the profile; without that change the saved-value read would have switched the page back to rows a moment after it opened. A saved choice of rows is honoured, and the albums of Lidarr keep rows as their default (the read of the layout takes the value for "nothing saved" as a parameter, and only the books pass covers). The toggle stays beside the order choice.
- **Tile.** The 2:3 cover with a small chip in its bottom corner (an icon in the dark palette of `ItemStateColors` and the state word on the scrim, as the library tiles of #827), the title in two lines (three from 200% text) and the series position ("2 of 5") with the year. The chip is at most 60% of the cover width and shrinks to fit; it is not read twice (the tile's spoken label carries the state) and has a tooltip with the word. The coloured bar down the side of the tile is gone. From 130% text the chip keeps the icon only and the state word is written under the cover, as the issue asks.
- **Menu.** Search and Monitor stay in the 48 dp three-dot menu and now also open on a long press (and as the long-press action of the tile for TalkBack); both are off while the page shows saved data that could not be read again, as before.
- **Not shared.** `StateCornerChip` and `TileFrame` live in `apps/arr_client` and a module cannot import them, so the module has its own small `BookCoverChip` with the same look. `ReadStamp` is not on this shelf: the author page already says in its own notice when the books are saved ones, and the shelf has no timestamp of its own.
- **Wording.** No new string: the state words are the existing ones and the series position, year and menu labels are the existing Readarr strings.
- **Not changed.** No path editing, no file moving, no new request or write, no new colour, no change to the allow list, no change to Lidarr.
- **Not run.** Widget tests on fakes at 320 dp from 100% to 300% text in light, dark and true black, and with artwork off. Nothing was run on a phone, with TalkBack or against a real Readarr; the device checklist has two unticked steps.
