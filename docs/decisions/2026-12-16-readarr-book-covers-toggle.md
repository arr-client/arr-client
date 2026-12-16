---
date: 2026-12-16
title: Readarr author page offers its books as a list or as a shelf of covers
---

The books of an author have a button, beside the choice of order, that switches between the rows the page has always had (the default) and a shelf of large portrait covers. Both orders are kept in both views: by release date, newest first, and by series, with the series header above its covers and the place in the series on each cover. The button is at least 48 dp tall, says "Covers" or "List" with an icon, and has a tooltip and a spoken label that name what it does ("Show the books as covers", "Show the books as a list").

The choice is remembered for the profile, for every author, the way the library keeps its list or grid choice. The plumbing of the Lidarr album covers is reused, not copied: the layout type and its scope on the instance context are now `CoversLayout` and `CoversLayoutScope` (renamed from the album names, behaviour unchanged), and the preferences repository keeps one row of the existing view preferences table for each shelf, under its own library key (`albums-layout` and `books-layout`), so the choice for albums does not change the choice for books. No schema change and no migration; copied with the other views when a profile is copied. Without a place to keep it the choice lasts while the page is open.

A cover is 2:3, portrait, as the cover of the library's Books shelf and of the row, not square like an album. It is one button for TalkBack, named by the book, its author, its year and its state, and the place in the series when it has one ("Book 3, Author Name, 2013, Downloaded, Book 1 of the series"). It shows the title in full (it wraps and is never cut), the place in the series and the year, and the state with an icon, a word and the state colour (`ItemStateColors`, nothing new). A tap opens the book page. The monitor switch and the search stay reachable from a 48 dp menu button on the cover, named for the book; both use the same code, confirmation and messages as the row, which is now shared between the row and the cover.

The shelf is a lazy `SliverGrid` for each group, so an author with hundreds of books does not build every cover. The columns follow the width and the text size: two at 320 dp, more when wider, and one at 200% and 300%. The height of a tile is worked out from the real wrapped height of the titles, details and state words of the group at that width and text size, so nothing is clipped. When artwork is off, the loader gives no picture and the cover shows the placeholder; the view asks for nothing itself.

Nothing is read or written that was not before, no colour is added, and the list view, the series order and the series read (only when By series is chosen) are unchanged.
