---
date: 2026-12-08
title: "Monitoring is not changed while Lidarr still does the first scan of the artist (#470)"
---

Reproduced on throwaway containers of Lidarr 3.1.6.5079 and 2.0.7.3849 without an indexer (removed
afterwards). Each of these was answered 202 while the first scan ran, and was undone when it ended, on both
versions:

- `PUT album/monitor`, monitoring and unmonitoring.
- `POST albumstudio`.
- `PUT album/{id}` with `monitored`.
- `PUT artist/{id}` and `PUT artist/editor` with `monitored` or `monitorNewItems`.

So all of them are refused, with the detection of `2026-12-08-lidarr-album-add-during-artist-scan`: the artist
carries `addOptions` and a queued or started `RefreshArtist`, `BulkRefreshArtist` or `RescanFolders` covers it.
Nothing is sent and the app says to try again after the scan. One request for several artists or albums is
refused whole if any of them is still scanned, so no part of it is reported as done.

Before such a write the app reads `GET command`. Only if a scan is queued or running does it read the artists
(for album writes, first `GET album?albumIds=`, a hundred at a time). If any of these reads fails, nothing is
sent.

Not chosen: a warning after sending, which still reports a change that will not last.

Not covered: on 3.1.6.5079 a quality profile and tags changed by `PUT artist/{id}` during the scan were also
back to the old values afterwards. An edit that leaves monitoring alone is not refused.
