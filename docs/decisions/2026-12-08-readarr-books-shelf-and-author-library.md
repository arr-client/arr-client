---
date: 2026-12-08
title: "Readarr has a books shelf beside its author library, and the bulk actions of authors (#481)"
---

The Books tab has an Authors and a Books view; the choice is kept per profile. A module offers a second list
through `LibraryShelves`, so the shared library framework (layouts, sorts, filters, saved filters, fast
scroll) serves both. The books view has no select mode.

The books are read with `GET book` without a parameter, `GET author` and the queue, three reads however many
books there are. `GET book` without a parameter embeds no author, so the author's name, sort name and quality
profile are joined from the author list. The editions a book page has read are kept in the cache.

Authors follow the web author index: its sort keys, with title called First name beside Last name, and
Monitored, Missing, Continuing, Ended, genre, metadata profile, quality profile and tag filters. The custom
filter builder's date, count, size, path and rating rules are not offered. The progress bar is
`availableBookCount` of `bookCount`.

Found on throwaway Readarr 0.4.18.2805 and Bookshelf 0.4.21.182 whose databases were filled by hand because no
metadata source was used (containers removed):

- `DELETE author/editor` answers 200 with `deleteFiles` and `addImportListExclusion` true, keeps the files and
  adds no exclusion. The app does not call it: selected authors are deleted one by one with
  `DELETE author/{id}`, which honours both. An author already gone counts as deleted; a failure after the first
  deletion is reported as an unknown outcome.
- `POST bookshelf` takes several authors at once, `PUT author/editor` applies `metadataProfileId` and
  `monitorNewItems`, and the `RenameAuthor` command takes `authorIds`.
- With renaming turned off on 0.4.18.2805, `RenameAuthor` kept the file names but moved files out of their book
  folders into the author folder. The confirmation says so.

Read in the upstream source, not run: the editor of several authors starts no refresh after a metadata profile
change, and a later refresh removes books without files that the profile leaves out. The edit confirmation says
so.

No root folder or path is sent.
