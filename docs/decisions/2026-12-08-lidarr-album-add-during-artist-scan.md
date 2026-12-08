---
date: 2026-12-08
title: "An album is not added while Lidarr still does the first scan of its artist (#463)"
---

Reproduced on throwaway containers of Lidarr 3.1.6.5079 and 2.0.7.3849 without an indexer (removed
afterwards). The known limit of `2026-12-08-lidarr-search-now-for-an-album` is real:

- A second album added before the scan had listed the artist's albums was answered 201 and monitored, and was
  unmonitored when the scan ended, on both versions.
- Once the scan had listed the albums, adding one was answered 409 (`UNIQUE constraint failed`), and
  monitoring it through `PUT album/monitor` was undone when the scan ended, on both versions.
- Until the scan has applied them, `GET artist` carries the artist's `addOptions`; afterwards the field is
  absent.
- Artists added by an import list were first scanned by `BulkRefreshArtist` (body `artistIds`), not
  `RefreshArtist`, and carried `addOptions` until it, or the `RescanFolders` after it, ended, on both versions.
- With "Rescan artist folder after refresh" set to "Never", `addOptions` stayed after the refresh, a manual
  refresh and a scan of all folders, with no command left running.

So before it adds an album, the app reads `GET artist?mbId=`. If that artist carries `addOptions` and
`GET command` lists a queued or started `RefreshArtist`, `BulkRefreshArtist` or `RescanFolders` that names the
artist or no artist, nothing is sent and the app says to wait for the scan. It says the scan "may" stop
monitoring the album: with the "Never" setting a later refresh of all artists is refused too, and it is not
known to change anything. The person adds the album again; the app does not wait,
poll or send anything later. `addOptions` alone does not refuse, or the "Never" setting would block the artist
for good. The commands alone do not either, since a routine refresh leaves monitoring as it is.

Not chosen: setting the album monitored again after the scan, which needs the app to stay open and watch a
scan of unknown length.

Not covered: monitoring an album from the artist or album page while the first scan runs is still undone by
the scan; the wiki says so.
