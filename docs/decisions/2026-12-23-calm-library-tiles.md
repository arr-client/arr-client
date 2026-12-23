---
date: 2026-12-23
title: "Library tiles are calm and poster-first, and old or failed library data uses the quiet stamp (discovery-first slice 10)"
---

The owner found the library "gross" and asked that the app not shout alerts. A title with no file was a red tile: a 4 dp red bar and a red fill behind the whole card, for every missing title in a library.

- **No fill, no bar.** `TileFrame` no longer takes the item state. It has no `StateAccent` bar and no tinted `Ink`; only the selected-row highlight remains. Grid, list and overview tiles are the same on every state.
- **The state is a small chip.** The grid tile shows its state (Missing, Downloading, Downloaded, Needs attention, Partly downloaded, Unmonitored, Unreleased, or Caught up for a series) as a corner chip on the poster with an icon and the word. This keeps the owner's colour key of 2026-12-05 (red missing, purple downloading, green downloaded): the colour is only the icon, on a dark scrim, with the word in light text. The icon colours are the dark tones in every theme, so they read on any picture (checked at 4.5 to 1 against the scrim over a white poster). The state line under the poster is gone from the grid; it stays on list and overview rows, without a fill, where there is room.
- **Honesty kept.** The state is still in the spoken label of every tile ("Film, 2020, Missing"), in words on the chip, and never by colour alone. The chip is excluded from semantics because the label already says it.
- **Larger artwork, typographic fallback.** Grid posters are 88, 112 and 144 dp wide (were 80, 104, 136), list posters 64 dp (were 56). With artwork off or missing, the typographic tile of slice 4 stands in.
- **Old and failed data are quiet.** `LibraryNotices` no longer shows the `StaleNotice` strip (grey fill, history icon, progress bar). A source that is reloading with saved data shows only the `ReadStamp` ("Read at 20:04", spoken "Last read at 20:04"). A source whose refresh failed with saved data shows the stamp, the failure in words with a `cloud_off` icon in the muted colour, and a Retry button, with `AutoRetry` kept. A source that failed with nothing saved keeps its words and Retry, without the red icon and fill. Retry stays reachable in each case.
- **Not changed.** `StaleNotice`, `StateScaffold`, `FailureMessage` and `StateBadge` stay as they are: they serve about 44 detail screens, the Wanted lists, collections and book series, each with its own tests, and are restyled with those screens. This slice does not touch them.
- **Not run.** Nothing was looked at on a device or with TalkBack; a release check step is added.
