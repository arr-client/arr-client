---
date: 2026-12-08
title: "Readarr lists unmatched files, adds missing authors, imports a file where it is and deletes one (#485)"
---

The Readarr page has **Unmatched files** (`GET bookfile?unmapped=true`): name, folder, size and quality.

Checked on throwaway containers of Readarr 0.4.18.2805 and Bookshelf 0.4.21.182 (removed afterwards), with
`api.bookinfo.pro` as the metadata source and small made-up ebooks, comparing the checksum, inode,
modification time and path of every file before and after. Tag writing and the recycle bin were at their
defaults (no audio tags, no recycle bin), and no root folder was a Calibre library.

- **A match** is `ManualImport` with `importMode` `auto`, `replaceExistingFiles` false and one file: the
  listed path and quality, the author, book and edition. Nothing on disk changed, also with the file outside
  the author's folder, beside a sidecar file, into a book that already had a file (on another edition), and
  with **Delete empty folders** turned on. The other file of the book stayed linked. The chosen edition
  became the monitored one. So the import is offered.
- The command ends "successful" whether or not the file was linked, so the app reads the book's files
  afterwards and says which it was. It says the file was not imported only when the command completed. A
  start with an unknown outcome or a server error, a command that was lost or did not complete, and a
  result that cannot be read are "not confirmed": **Match** and **Delete file** stay locked for that file
  until the app is restarted. The lock belongs to the server's id and address, not to the connection, so it
  survives a profile switch or turning the server off and on, and it is set before the file is read for the
  import, so leaving and re-entering the page at that moment finds it.
- **Add missing authors** is `RescanFolders` with `addNewAuthors` true and `filter` `matched`, for every root
  folder. Readarr added an author and linked a file; nothing on disk changed. Bookshelf answered
  "successful" having matched nothing while its metadata source answered 429, and did not look the same
  unchanged files up again, so the app counts the files that left the list and claims nothing more.
- **Delete** is `DELETE bookfile/{id}`. Only that file left the disk.
- The module's adapter, through the write allow-list, then ran all four against both servers: the only
  files gone afterwards were the two it deleted.

The tag settings are read from `GET config/metadataprovider`, only read. Tried on 0.4.18.2805 with a made-up
MP3 holding a comment, a composer and a tag of its own: with `scrubAudioTags` on, an import removed all
three when `writeAudioTags` was `allFiles` and kept them when it was `newFiles`; with scrubbing off and
`allFiles` they stayed. Both questions warn when scrubbing is on and existing files are written (`allFiles`,
`sync`), or when the app cannot tell, and ask again if that changed while the question was open. This was
not tried on Bookshelf, whose metadata source answered 503.

**Add missing authors** scans every root folder, Calibre libraries included, where writing tags can rename
or move a file (`CalibreProxy.SetFields`). With a root folder that is a Calibre library, or does not say,
it is refused unless `writeAudioTags` is `no` or `newFiles` and `writeBookTags` is `newFiles`.

Read from the source of both and not tried: a server set to write tags may rewrite the tags of a matched
file, so both questions say so. A server with a recycle bin moves a deleted file there. A path outside every
root folder would be moved into the author's folder by an import, and in a Calibre library Calibre manages
the files. The app offers neither match nor delete for those two. The folders are read again before a
match or a delete is sent, and nothing is sent unless the server still lists that id with that path.

No path is typed. No screen was tried against a real server.
