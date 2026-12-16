---
date: 2026-12-16
title: "Readarr Statistics has a Most missing card with the ten authors that miss the most books, from the library already read (#706)"
---

Statistics told how many books are missing in total, not where. The card Most missing lists the authors with the biggest gaps.

- **Rule.** The same as the total: only monitored authors, and an author's gap is its monitored books minus its books on disk, counted when above zero. Authors with no gap, unmonitored authors and authors with no books are left out. The gaps of all authors add up to the missing books figure of the totals; a test proves it over mixed libraries.
- **Order and size.** Biggest gap first, ties by title, ten rows at most. The card is left out when no author has a gap.
- **Row.** The author name, "N books missing" in the Missing tone with the Missing icon, and a bar of missing over monitored books. A row opens the author through the library provider's detail route, pushed on the stack so Back returns to Statistics. The card can be shown as a table (author, missing, monitored books), like the other cards.
- **No new read.** The author list Statistics already reads carries the figures. No request, write, fixture or allow-list entry was added, and no new colour.
- **Sharing.** The card is in the book files and the Lidarr card (#705) has its own. The only thing shared is wording: the card title uses the ARB key `statsChartMostMissing` of the Lidarr card, whose description was widened to name the authors, and the table heading reuses `statsColMissing`. No widget or `packages/ui` file is shared.
- **Tests.** Ranking (ties, unmonitored, zero gap, no books, more on disk than monitored), the ten row limit, the sum against the total, rows, order, table, opening the author, the empty case and 320 dp at 200% and 300% text in light, dark and true black. Dropping an author from the gaps, a wrong count on a row, the unmonitored rule and the tie order each made tests fail. Not run against a server, on a device or with TalkBack.
