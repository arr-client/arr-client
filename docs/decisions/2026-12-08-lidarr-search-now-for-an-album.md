---
date: 2026-12-08
title: "Search now on an album add is asked of the artist scan for a new artist and sent as AlbumSearch for one the server has (#461)"
---

Checked on throwaway containers of Lidarr 3.1.6.5079 and 2.0.7.3849 without an indexer, reading the command
list and the log after each add and again after a later `RefreshArtist` (containers removed afterwards; no
fixture was recorded, since the added requests answer in shapes already recorded).

What `POST album` with `addOptions.searchForNewAlbum: true` did:

- New artist: 2.0.7.3849 sent one `AlbumSearch` after the scan. 3.1.6.5079 sent none until the next
  refresh of the artist.
- Artist the server has: neither version sent one until the next refresh of the artist.

So the app always sends `searchForNewAlbum: false`, and both versions behave alike with what it sends now,
so nothing depends on the detected version:

- **New artist**: `addOptions.searchForMissingAlbums` on the artist carries the choice. Both versions sent
  one `MissingAlbumSearch` for the artist after the scan, which searched the chosen album and no other,
  because `albumsToMonitor` leaves only that one monitored. It leaves out an album whose release date is to
  come, and the add screen says so. Without a `foreignAlbumId` the artist's other albums could be searched,
  so such an add is refused.
- **Artist the server has**: after the add, the app sends `AlbumSearch` with the new album's id. If that
  request fails, the album stays added and the app says the search did not start.
- **Artist added since the search was made**: the lookup result still shows the artist as new, and Lidarr
  ignores the artist's `addOptions` then. With Search now on, the app first asks `GET artist?mbId=`, and
  treats an artist it finds as one the server has.
- **Search now off**: no search on either version, also after a later refresh.

Known limit: a second album added with Search now while Lidarr still scans the artist of the first can be
searched twice, by the command and by the scan's search.

This replaces the last part of `2026-12-07-lidarr-new-artist-album-stays-monitored`, which sent
`searchForMissingAlbums: false`.
