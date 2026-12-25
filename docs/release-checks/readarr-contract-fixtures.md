## Readarr contract fixtures

The recordings of Readarr 0.4.18.2805 existed already (`packages/modules/readarr/test/fixtures/0.4.18.2805`).
The recordings of Bookshelf 0.4.21.182 held only the status, authors, books, editions and search. This round
recorded 13 more from the Bookshelf container, on 2026-12-09 (UTC), sanitised with
`tool/sanitize_fixture.dart`, in `packages/modules/readarr/test/fixtures/0.4.21.182`: the queue with a
download the server could not import, the files of that download and their reprocess answer, the history,
history since, the blocklist, the files of an author, Wanted (missing and cutoff), the releases of a book,
the rename and retag previews, and the answer to a rescan command.
`packages/modules/readarr/test/contract/bookshelf_activity_test.dart` runs the module's adapters over them:
the queue, the manual import candidates and reprocess, the history and its kinds, history since, the
blocklist, Wanted, the releases and their rejections, the rename and retag previews, and the rescan
command.

Not recorded and not claimed: a download that transfers, a Calibre library, import lists, a book with a
release date to come, the add of an author or a book (the recordings of 0.4.18.2805 hold them), Bookshelf
reads other than those above, and every screen, emulator or phone.
