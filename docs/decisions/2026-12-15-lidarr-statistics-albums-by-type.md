---
date: 2026-12-15
title: "Lidarr statistics show albums by type from one read of every album (#660)"
---

#420 left "albums by type" out of the Lidarr Statistics screen because the artist read carries no album types and `GET album` was only read per artist. Recorded on 2026-12-15 against throwaway containers of Lidarr 3.1.6.5079 and 2.0.7.3849 (one artist, 30 albums, metadata profile Album, EP and Single): `GET api/v1/album` with no parameter answers every album of the library in one request, each with `albumType`. The containers were removed afterwards.

- **One read, no write.** `LidarrApi.allAlbums` is a plain `GET album`, the request the read allow-list already permits (every parameter optional). Nothing is written, no write allow-list entry is added. The Lidarr library adapter implements a new capability, `AlbumTypeStatistics` (core), that returns a count per type; an album with no type counts as Other, the word the album screens already use.
- **Read on the Statistics screen only.** The read starts when Statistics is opened and again on refresh or retry, never from the Home page or the library. It does not hold up the rest of the screen: it has its own progress bar, its own failure notice with Retry, and a library with no album shows no card.
- **Size.** An album record carries its releases, about 10 KB each, so a library of several thousand albums answers with tens of MB. The client's response limit (64 MB) turns a larger answer into a stated failure of this card; the other charts are not affected. The owner is the only user until v1.0, so no paging workaround was built; Lidarr has no slimmer album read.
- **No link.** The library has no filter by album type, so the rows do not open the library (as with the size bars).
- **Fixtures.** `album_library.json` for both versions, sanitised with `tool/sanitize_fixture.dart`, never written by hand. `album_types_test.dart` and `versions_test.dart` read them.
- **Not run.** The screen on a device and against a real library of thousands of albums; Lidarr versions other than the two recorded.
