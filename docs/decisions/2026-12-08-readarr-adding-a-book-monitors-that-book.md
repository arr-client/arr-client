---
date: 2026-12-08
title: "Adding a book of a new author monitors that book only unless all books are asked for; Monitor new books is offered (#477)"
---

Checked on throwaway containers of Readarr 0.4.18.2805 and Bookshelf 0.4.21.182 without an indexer, with
request bodies of the shape the app sends (removed afterwards; no fixture was recorded, since the app reads
nothing in a new shape). Both took their metadata from `api.bookinfo.pro`; Readarr's own default source
answered a name search with an empty list. One author with 27 books was used, and the book added was neither
the first nor the latest. The servers were restarted between adds, because adding an author again after
deleting it made the scan fail with "Can't insert model with existing ID" until a restart.

A book of a new author, after the first scan:

| Sent for the author | Added book | Books monitored | Author |
|---|---|---|---|
| `monitor` `all` | monitored | 27 | monitored |
| `monitor` `missing` (Readarr only) | monitored | 27 | monitored |
| `monitor` `future` | unmonitored | 0 | monitored |
| `monitor` `existing`, `first`, `latest` (Readarr only) | unmonitored | 0, 1, 1 | monitored |
| `monitor` `none` | unmonitored | 0 | unmonitored |
| `booksToMonitor` with the book, any `monitor` but `none` | monitored | 1 | monitored |
| `booksToMonitor` with the book, `monitor` `none` | monitored | 1 | unmonitored |

So the add sheet of a book offers **Only this book** (the default) and **All books**:

- Only this book sends `booksToMonitor` with the `foreignBookId` and `monitor` `future`.
- All books sends `monitor` `all` and no `booksToMonitor`.
- The other options are not offered for a book: each either unmonitors the added book or is overridden by
  `booksToMonitor`. They remain for adding an author and for **Monitor option** on an author.
- A book add never starts with the remembered Monitor option and does not replace it, so the next author add
  starts as it did.

**Monitor new books** (all, none, only newer; `monitorNewItems`) is offered when an author is added, when a
book of an author is added, and in Edit author, where it is sent only when changed. A book that a later
refresh listed again (it was deleted first) was monitored with `all`, unmonitored with `none`, and with `new`
monitored only when it was the newest.

**Search now** needs no change: `searchForNewBook` gave one `BookSearch` with the added book's id, for a new
author and for one the server has, on both. With it off, none was sent.

**A second book while the author is first scanned.** Added then, the second book was answered 201 and was
unmonitored when the scan ended (every Bookshelf run, one of two Readarr runs), because the scan monitors
only the first add's `booksToMonitor`. As for Lidarr albums (#463), the app reads `GET author` before it adds
a book; if the author carries `addOptions` and `GET command` lists a queued or started `RefreshAuthor`,
`BulkRefreshAuthor` or `RescanFolders` that names the author or none, nothing is sent and the app says to wait.
An author found there that the search result showed as new is sent as the server holds it.

The module's own adapter, through the write allow-list, was then run against both: the second add was refused
during the scan; after it, only the first book was monitored; adding the by then listed book from the old
search result was answered 409, which the app takes as already there; the edit of Monitor new books was kept;
and one `BookSearch` had been sent. No screen was tried against a real server.
