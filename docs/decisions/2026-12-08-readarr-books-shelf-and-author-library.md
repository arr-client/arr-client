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
  deletion is reported with how many were deleted, why the next one failed and how many were not sent.
- `POST bookshelf` takes several authors at once, `PUT author/editor` applies `metadataProfileId` and
  `monitorNewItems`, and the `RenameAuthor` command takes `authorIds`.
- With renaming turned off, `RenameAuthor` kept the file names but moved files out of their book folders into
  the author folder, on both versions. With renaming on and the default book format they stayed in their book
  folders under new names. With renaming on and a format without a book folder (tried on 0.4.21.182) they moved
  into the author folder, as that format says.

Rename files is not sent while renaming is off, because the app does not move files (#261, #268) and a warning
would not stop it. This is the shared gate of #506 (`startRename`, `RenameGated`): the app reads `renameBooks`
from `GET api/v1/config/naming` before it asks for the confirmation, and the module reads it again right before
the command. Only `true` allows the command. A server
with renaming off is named in place of the confirmation, with the reason; if the setting cannot be read or is
not a boolean, nothing is sent and the app says so. The setting is never written. Servers that can rename stay
in a selection of several. With renaming on, the confirmation says that files go into the folders of the naming
format, and that a format without a book folder takes them out of their book folders.

Read in the upstream source, not run: the editor of several authors starts no refresh after a metadata profile
change, and a later refresh removes books without files that the profile leaves out. The edit confirmation says
so.

No root folder or path is sent.

A backup leaves out the layout, sort and filters of the books view and the choice between Authors and Books
(`viewLibraries` has no book kind); after a restore the Books tab starts on Authors with the default view. This
stays so for now.

The Authors and Books chips scroll with the list and are hidden while authors are selected; while a list is
loading or failed they stay above the message. The selection actions take at most six tenths of the library's
height and scroll within it, so that large text on a small phone leaves room for the list.
