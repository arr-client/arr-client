---
date: 2026-12-07
title: "Adding an album of a new artist behaves as Lidarr does, the artist is sent with the album to monitor, and the add screen says the search starts after the artist is scanned (#425)"
---

Adding an album of a new artist behaves as Lidarr does, and the add screen says the search starts after the
artist is scanned (T122). The real-server check (#414) found that Lidarr 2.0.7.3849 and 3.1.6.5079 leave the
album and the artist unmonitored once they have refreshed the new artist, whatever the monitor option, so the
album the person asked for was never searched for.

- The artist sent with the album carries `addOptions.albumsToMonitor` with the `foreignAlbumId` of the album
  next to the chosen monitor option and `searchForMissingAlbums: false`. Both versions keep that album
  monitored after the refresh and leave the other albums of the artist as the monitor option says.
- `monitor: "specificAlbum"` is not used: both versions refuse it with 400.
- An artist added on its own is sent as before, without `albumsToMonitor`.
- An album of an artist the server already has leaves the artist as it is.
- Only the 3.1.6.5079 lookup fixtures are recorded; the 2.0.7.3849 result comes from the hand check of round 1 and has no recorded fixture.
