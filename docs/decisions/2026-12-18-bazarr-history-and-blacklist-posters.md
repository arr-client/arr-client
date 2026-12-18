---
date: 2026-12-18
title: "Bazarr History and Blacklist rows show the poster of the title, from the ids they already carry (#795)"
---

History rows were text only and Blacklist rows had a generic block icon, while Browse and Wanted draw the poster.

- **Where the poster comes from.** The row uses `wantedPoster(mediaRef)`, the same reference Wanted builds from the ids in the row (movie: `radarrId`; episode: the series id), drawn by the same `PosterThumb` through the same artwork loader. No request is added and no read is made per row: the history and blacklist reads already carry the ids, and the picture is asked for only when the row is built by the lazy list, decoded at the thumbnail width and cached by the shared image cache.
- **Honest states.** A picture that is gone or fails shows the placeholder with the title's initials and the row stays readable and tappable. When Bazarr refuses pictures the existing `PosterHint` line is shown once at the top of the History and Blacklist lists, and no further picture is asked for. With artwork off the loader gives nothing and every row shows the placeholder. The poster is excluded from the row's spoken label, so nothing is announced twice.
- **Title screens.** `HistoryEventTile` takes an optional `source`; only the History and Blacklist tabs pass it. The title-scoped history on a movie, series and episode screen passes none and shows no poster, since the header already has one.
- **Not changed.** No new write, no change to what History or Blacklist read, no path display. No fixture was recorded and no server was started: the tests use the recorded `movies_history`, `episodes_history`, `movies_blacklist` and `episodes_blacklist` of Bazarr 1.6.2.
- **Layout.** The 48 dp wide poster takes room from the text; the sweep at 320 dp from 100% to 300% text in steps of 25% in the light, dark and true black themes shows no text cut off and the tap targets at least 48 dp. The 300% blacklist-add test needed a taller test view because the rows are taller.
- **Tests.** Posters of movie and episode rows on both tabs with the asked paths; placeholder when the picture is gone, fails or the artwork is off; the refusal line once, with no more asked after a refresh; no poster label spoken; a failed poster row still opens its title; a list of 60 builds only the rows near the screen; no poster in the title screen's history. Mutated, and a test failed by an assertion: the History poster image removed, and the poster passed to the title screen's history.
- **Not run.** Nothing was run on a device, with TalkBack or against a server.
