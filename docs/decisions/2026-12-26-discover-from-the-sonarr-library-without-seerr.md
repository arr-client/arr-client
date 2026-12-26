---
date: 2026-12-26
title: "The Discover tab shows rails from the Sonarr library and an invitation for a profile without Seerr"
---

A profile with Sonarr and no Seerr had no Discover tab, and the Discover page of the Sonarr service was a dead end that said it needed Seerr. Sonarr has no preview of its import lists, so nothing outside the library can be suggested without Seerr. What is true and available is the library itself.

- **The tab is offered** when a service of the series category has a library (`seriesDiscoverInstanceId`), in addition to the earlier rules. A Radarr without import lists still adds no tab.
- **Rails come only from the library.** Recently added, Returning soon (continuing series whose next air date is not in the past, soonest first), Ended series (latest finale first), and By genre and By network tiles that open a page of the library series with that genre or network. Every heading is followed by "From your library"; nothing is called a suggestion or a recommendation. A rail with nothing in it is left out.
- **An invitation, not an error.** The first screen is a search row (when the profile can search) and one card that says what Seerr would add and has an Add Seerr button that opens the service picker. The card stays while the library loads or fails.
- **Seerr wins.** With Seerr present the tab and the Sonarr Discover page are unchanged.
- **More than one shelf.** When Radarr (with import lists), Sonarr, Lidarr or Readarr offer rails with no Seerr, the tab shows a Movies, Series, Music and Books choice of chips that wrap (icon and word, a check on the selected one, text capped at 250% inside the chips), opening on the first that applies, and one set of rails at a time. With one shelf there is no choice.
- **Honest data.** One read of the series library feeds every rail. A failed read says so with the reason and Retry; a failed read with a saved copy keeps the posters with a Read at stamp and a line that they are old. Artwork follows the third-party artwork setting.
- **The old dead-end texts are removed**, and the Radarr page keeps its own message for a Radarr without a Seerr and without import lists.
