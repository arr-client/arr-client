---
date: 2026-12-16
title: Lidarr artist page offers its albums as a list or as a wall of covers
---

The Discography of an artist has a button, level with the first group heading, that switches between the rows the page has always had (the default) and a wall of large square covers. The groups by album type, newest first, are kept in both views. The button is at least 48 dp tall, says "Covers" or "List" with an icon, and has a tooltip and a spoken label that name what it does ("Show the albums as covers", "Show the albums as a list").

The choice is remembered for the profile, for every artist, the way the library keeps its list or grid choice: one row of the view preferences table (no schema change, no migration), copied with the other views when a profile is copied, and handed to the module through a small `AlbumsLayoutScope` on the instance context, as the episode columns of Sonarr are. Without a place to keep it (a test, or no profile) the choice lasts while the page is open.

A cover is one button for TalkBack, named by the album, its type, its year, its state and its tracks ("Third, Album, 2008, Missing, 0 of 23 tracks"). It shows the title in full (it wraps and is never cut), the year and the secondary types, the state as a chip with an icon, a word and the state colour (`ItemStateColors`, nothing new), and a thin bar of the tracks on disk over the foot of the cover, drawn by the same code as the tracks bar of the artist and album pages. A tap opens the album page. The monitor switch and the search stay reachable from a 48 dp menu button on the cover, named for the album; both use the same code, confirmation and messages as the row.

The wall is a lazy `SliverGrid` for each group, so an artist with hundreds of albums does not build every cover. The columns follow the width and the text size: two at 320 dp, more when wider, and fewer as the text grows, so one at 200% and 300%. The height of a tile is worked out from the real wrapped height of the titles, years and state words of the group at that width and text size, so nothing is clipped. When artwork is off, the loader gives no picture and the cover shows the placeholder; the view asks for nothing itself.

Nothing is read or written that was not before, no colour is added, and the list view, the grouping and the tracks bar are unchanged. Readarr's books follow in a separate story.
