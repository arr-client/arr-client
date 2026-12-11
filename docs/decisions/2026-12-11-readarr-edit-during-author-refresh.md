---
date: 2026-12-11
title: "A change is not sent while Readarr refreshes the author (#599)"
---

Reproduced on a throwaway container of Readarr 0.4.18.2805 (the last Readarr release, removed afterwards), with metadata from `https://api.bookinfo.pro` and one author whose first scan had ended. A command for the refresh, then a write while it ran: the write was answered 200 and read back as changed, and read back as the old value once the refresh had ended. Undone: `PUT author/{id}` with monitoring, the quality profile, tags or what happens to new books, and `PUT author/editor`, under `RefreshAuthor` for the author, `BulkRefreshAuthor` naming the author, and `RefreshAuthor` without an author (all authors). Kept: the same write under `RescanFolders`, `PUT book/monitor` and `POST bookshelf` under `RefreshAuthor`. This is the hazard of `2026-12-11-lidarr-edit-during-artist-refresh`, and the owner's choice there applies: refuse, do not send and warn.

A queued or started `RefreshAuthor` or `BulkRefreshAuthor` that names the author, or no author, is treated like the first scan: monitoring an author, an edit of an author and an edit of several authors send nothing, and the app says that Readarr is refreshing the author, whether the refresh is queued or running, that changes made now can be undone, and to try again when it has finished. The screen re-reads.

- Detection: `GET command`, and only if a refresh or a rescan covers one of the authors, `GET author`. A failed read still sends nothing. No author is read for a selection of none.
- One request for several authors is refused whole if any of them is being refreshed, and the message says how many of the selection are.
- An author that has not finished its first scan (`addOptions` present) is reported as that, ahead of the refresh message.
- `RescanFolders` alone does not refuse: it did not undo a change.
- A refresh of all authors (the scheduled one) refuses edits to every author while it is queued or running; this is the cost the owner accepted for Lidarr.
- There is no command-age guard: a command that stays listed as queued or started, even a stuck one, blocks edits for as long as it stays listed (same as Lidarr).
- An edit or bulk edit that changes nothing is not checked and sends nothing.
- Not guarded, because the same check on the server kept them: monitoring a book, applying a monitoring option to an author.

Limit: the check and the write are two requests. A refresh that starts between them cannot be detected, and the write can still be undone. A queued refresh was not seen on the server (a started one always was, for the commands tried); queued is refused on the same reading as for Lidarr and was tested with a recorded command whose status was set to queued. The same server setup was not tried on Bookshelf.
