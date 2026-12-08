---
date: 2026-12-08
title: "Artist edits and edition choices wait for the first scan of the artist (#490)"
---

Reproduced on throwaway containers of Lidarr 3.1.6.5079 and 2.0.7.3849 without an indexer (removed
afterwards). Each of these was answered 202 while the first scan ran:

- `PUT artist/{id}` with a quality profile or tags: undone when the scan ended, on both.
- `PUT artist/editor` with a quality profile, or with tags added, removed or replaced: undone, on both.
- `PUT artist/{id}` with a metadata profile: undone on 3.1.6.5079, kept on 2.0.7.3849 (tried once).
- `PUT album/{id}` choosing an edition: the chosen edition stayed, but "switch editions automatically" turned
  back on in three of four tries. Once on 3.1.6.5079 the album was left with two monitored editions, and
  Lidarr answered 500 to every read of it afterwards.

So Edit artist, the monitoring, quality profile and tag changes of a selection, and an edition choice are
refused like the monitoring changes of `2026-12-08-lidarr-monitoring-during-artist-scan`, with the same
detection and reads. The two messages became one that does not name monitoring. One version is not treated
differently from another. An edit with nothing to send reads nothing.

Not covered:

- Delete, renaming files (of a selection too), deleting a file, changing a file's quality and the rename and
  retag previews are still sent during the first scan.
- Whether the scan undoes a changed file quality was not tried, as the containers had no audio files.
- A refresh after the first scan. A `RefreshArtist` started later on a settled artist also put back a quality
  profile, tags and monitored that were changed while it ran, on both versions. The app still sends those
  changes and reports them as done. That is wider than this issue and than #470.
