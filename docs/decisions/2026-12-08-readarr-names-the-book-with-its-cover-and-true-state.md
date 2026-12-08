---
date: 2026-12-08
title: "Readarr queue, history, blocklist, calendar, Home and notifications name the author and book, show its cover and its true state (#478)"
---

The queue and every history read send `includeAuthor=true` and `includeBook=true`, both already on the
allow-list. A queue entry with a book reads "Author - Book" above the release name; its details also give the
author, indexer and custom format score. History rows and the blocklist read "Book: Author - Book". Download
problem and import notifications use the same name; notifications show no picture for any service. An entry
the server matches to no book keeps the release name and no cover. Book covers are portrait.

Covers on the calendar, the blocklist and the author history come from the server. The book embedded in a
queue or history record lists the metadata source's web address as `url` and no `remoteUrl` (recorded on
0.4.18.2805), so that address is read as a remote cover, loaded under the rule for public artwork and without
the server's credentials. With third-party artwork turned off, the queue, history, Recently added and
Downloaded today show the placeholder.

Two reads do not carry the book, found on throwaway Readarr 0.4.18.2805 and Bookshelf 0.4.21.182 whose
databases were filled by hand because no metadata source was used (containers removed):

- `history/author` without a `bookId` embeds the author and not the book, so the author's books are read with
  it (`GET book?authorId=`). If that read fails the events show without a book name. The history section of the
  author page names books from the list it already holds, so it asks for no second copy; only Show all does.
- The blocklist embeds the author and the book ids only, so the books are read with `GET book?bookIds=`. One
  id the server no longer holds makes that whole request answer 500; the ids are then asked one at a time. An
  entry whose book cannot be read, or that has several books, names the author alone.

The same two servers answer the calendar without `unmonitored=true` with monitored books of monitored authors
only, and with it with every book. The app now sends the option, and a monitored book of an unmonitored
author reads Unmonitored in the calendar, as for Lidarr (#488). The answers are recorded as
`overview_calendar_monitored_only`, `overview_calendar_with_unmonitored` and
`activity_history_author_embedded`.

The queue details label the author or artist by the kind of the entry's parent, so an entry with an author
but no book, or an artist but no album, is not labelled Series.

Authors and books read the queue by the shared `QueueEffect.ofAll`: a stalled, failed or import-blocked
download reads Needs attention, and a transfer beside a blocked entry reads Downloading.

`bookFileRetagged` reads "File retagged" and `bookImportIncomplete` "Import incomplete"; with "Download
imported" they have their own words and icons on the author and book pages too. This replaces, for Readarr,
the last line of the decision of 2026-12-07 (#428), which said Readarr never writes these words.
