---
date: 2026-12-11
title: "A change sent while Lidarr refreshes the artist is not called done (#495)"
---

Reproduced on a throwaway container of Lidarr 3.1.6.5079 (removed afterwards), with an artist whose first scan had ended (`addOptions` gone, no command running). `POST command` `RefreshArtist` for it, then `PUT artist/{id}` with quality profile 2, tag 1 and `monitored: true` while the refresh ran: answered 202, read back as changed, and read back as quality profile 1, no tags and not monitored once the refresh had ended. The earlier round on 3.1.6.5079 and 2.0.7.3849 (`2026-12-08-lidarr-edits-during-artist-scan`) saw the same on both versions.

The first-scan case is refused, because it lasts until the person tries again. A refresh is routine and scheduled, so refusing every write during every refresh would block often. So the write is sent, and when a queued or started `RefreshArtist` or `BulkRefreshArtist` that names the artist, or no artist, was in `GET command` before it, the result is not "done": the app says the change was sent, that Lidarr is refreshing the artist and may put the old values back, and to check the artist afterwards. This is the shape of a failure message (`NotReady`), so a screen shows it as it shows a refusal and re-reads the real values.

- Same detection and reads as the first scan: `GET command`, and only if a scan covers one of the artists, the artists (albums first for album writes). A failed read still sends nothing.
- A first scan (artist with `addOptions`) is still refused whole, before the refresh warning.
- `RescanFolders` alone does not warn: it was not shown to undo a change.
- A write the server refuses reports its own failure, not the warning.
- Applies to every write that is guarded for the first scan: monitoring, monitor options, artist and bulk edits, edition choice.

Not chosen: refusing during any refresh; waiting for the refresh and sending again, which needs the app to stay open and watch a refresh of unknown length.

Readarr has its own copy of the first-scan code (`first_scan.dart` in its module, not shared) and was not changed. Whether a refresh of an author undoes edits was not tried.

The owner has not yet said whether a warning is the wanted answer (#495 asked); this is the proposal of the issue, built.
