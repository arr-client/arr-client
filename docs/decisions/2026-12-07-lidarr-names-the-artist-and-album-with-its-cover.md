---
date: 2026-12-07
title: "Lidarr queue, history, blocklist, calendar and Home name the artist and album with its square cover (#412)"
---

`LidarrApi.queue` sends `includeArtist=true` and `includeAlbum=true`; the album history, the artist history and the all-events history send the same two. Both names were already on the read allow-list for `queue`, `history` and `history/artist`, so no parameter was added. The recorded Lidarr 3.1.6.5079 queue, history, calendar and import fixtures already carry the embedded `artist` and `album` objects, so the contract tests use the recorded answers as they are, with nothing embedded by hand; the test server drops the two objects unless the request asks for them, so each test fails if a read forgets the parameter.

The embedded album is mapped to `QueueAlbum` in core (title, artist name, album images) and to the details (indexer, added, estimated completion, custom format score, output path; the artist name in the series field, shown as Artist). Lidarr sends no languages on a queue record, so none are shown. A download no artist matches has no album and keeps the release name and no cover; it still offers manual import. `QueueEffect` is unchanged.

History and blocklist rows read the embedded `artist` and `album` when no `series` or `movie` is present: a history event reads "Artist - Album", an event with the artist alone (no album) names nothing, and a blocklist record, which the server sends with the artist and the album ids but not the album, names the artist. The recorded blocklist record has no album title, so the blocklist names the artist only.

Album covers are square: the queue row, the calendar tiles (agenda, week, month sheet) and the Downloaded today and Recently added rows use `CoverThumbnail`, the shared artwork widget in a 56 dp square, with the album placeholder when there is no image. The calendar and the imports read the album images (`images` of the calendar album, `album.images` of the import event). Notifications are not changed.
