---
date: 2026-12-08
title: "Readarr Wanted controls, History and Blocklist filters and read-only import lists (#486)"
---

`ReadarrWantedAdapter` is a `WantedControls`, `ReadarrHistoryAdapter` a `HistoryControls` and
`ReadarrLookupAdapter` an `ImportLists`, so the shared screens serve books. Checked on throwaway containers
of Readarr 0.4.18.2805 and Bookshelf 0.4.21.182 (removed with their volumes), both taking metadata from
`api.bookinfo.pro`, with two public authors. A throwaway Newznab answer served by nginx let `BookSearch` set
a search time. The history, blocklist and book file rows were written into the databases by hand, since
nothing was downloaded. The module's adapters were then run against both through the write allow-list. No
screen was tried against a real server.

Wanted: `GET wanted/missing` and `wanted/cutoff` honour `monitored=true|false` and the four keys of
upstream's page, `releaseDate`, `books.title`, `authorMetadata.sortName` and `books.lastSearchTime`; an
unknown key is a 500, so the allow-list holds exactly those four. `lastSearchTime` is sent only for a book
that was searched. Readarr stores it since a migration of February 2024, which the tags show in 0.3.20 and
not in 0.3.18, both below the minimum 0.4, so last searched is offered on every supported version. The
order by creator reads **Author** for books alone and **Artist or author** with music in the same profile.
Until an order is chosen, Readarr still lists the newest release first, as before (`WantedDefaultOrder`).
With Lidarr in the same profile the one sort button names Lidarr's default, title, while Readarr's list stays
newest first until an order is picked.
Monitor selected is `PUT book/monitor` with `bookIds` and `monitored`; an unknown id is a 500 that the app
reads as gone. `monitored=false` also lists monitored books of unmonitored authors: such a row reads
Unmonitored, and its monitor action still follows the book's own flag.

History: `GET history` honours `eventType`, repeated, and ignores `quality`, `authorIds`, `protocol` and
`startDate`. The seven kinds offered are those of Lidarr (1, 3, 4, 5, 6, 9, 10); Download imported and
Import incomplete show under All. Quality (from `qualitydefinition`) is applied on the device to each page,
so a page may be empty while older pages remain. There is no author or language choice, so a filter naming
one shows nothing from Readarr and sends no request. `GET blocklist` ignores `protocols`, `protocol`,
`authorIds` and `quality`; the protocol is applied on the device before the books of the page are read.
Such a page may be empty with more to come, so the blocklist's **Select all** now judges progress by the
page it reached, not by the number of rows, for every service.

Known limit of the shared sheet, not changed here: quality choices of all services are merged by the
server's numeric id, so with books and video in one profile a number stands for the first service's name and
matches a different quality on the other.

Import lists, read only: `GET importlist`, with profile names from `qualityprofile` and `metadataprofile`.
There is no enabled flag, so every list reads as on and `enableAutomaticAdd` says whether it adds by
itself. `shouldMonitor` is `none`, `specificBook` or `entireAuthor`; `listType` is `goodreads`, `hardcover`
(Bookshelf), `program` or `other`. Recorded: Goodreads list and series, LazyLibrarian, Readarr and, on
Bookshelf, Hardcover; only the Readarr list could be saved with automatic adding on. The Goodreads lists
that need a sign-in were not recorded.
