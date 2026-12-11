---
date: 2026-12-11
title: "A change is not sent while Lidarr refreshes the artist (#495)"
---

Reproduced on a throwaway container of Lidarr 3.1.6.5079 (removed afterwards), with an artist whose first scan had ended (`addOptions` gone, no command running). `POST command` `RefreshArtist` for it, then `PUT artist/{id}` with quality profile 2, tag 1 and `monitored: true` while the refresh ran: answered 202, read back as changed, and read back as quality profile 1, no tags and not monitored once the refresh had ended. The earlier round on 3.1.6.5079 and 2.0.7.3849 (`2026-12-08-lidarr-edits-during-artist-scan`) saw the same on both versions; 2.0.7.3849 was not tried again.

The owner chose to refuse, not to send and warn. A queued or started `RefreshArtist` or `BulkRefreshArtist` that names the artist, or no artist, is treated like the first scan of `2026-12-08-lidarr-edits-during-artist-scan`: every guarded write (monitoring, monitor options, artist and bulk edits, an edition choice) sends nothing, and the app says that Lidarr is refreshing the artist, whether the refresh is queued or running, that changes made now can be undone, and to try again when it has finished. The screen re-reads.

- Same detection and reads as the first scan: `GET command`, and only if a scan covers one of the artists, the artists (albums first for album writes). A failed read still sends nothing.
- One request for several artists is refused whole if any of them is being refreshed, and the message says how many of the selection are.
- A first scan (artist with `addOptions`) is reported as before, ahead of the refresh message.
- `RescanFolders` alone does not refuse: it was not shown to undo a change.
- A refresh of all artists (the scheduled one) refuses writes to every artist while it is queued or running, as the scheduled refresh can undo a write to any of them; this is the cost the owner accepted.

Limit: the check and the write are two requests. A refresh that starts between them cannot be detected, and the write can still be undone. The same holds for the first-scan check.

Readarr has its own copy of the first-scan code (`first_scan.dart` in its module, not shared) and was not changed. Whether a refresh of an author undoes edits was not tried.
