---
date: 2026-12-07
title: "An artist can be added and edited with what it does with new albums: all, none or new (#413, part 3)"
---

Lidarr 3.1.6.5079 answers a new artist with `monitorNewItems` `new` when it was added with that value (recorded on a throwaway container as `artist_monitor_new.json`), so the three values the server takes are `all`, `none` and `new`. Sonarr takes only `all` and `none`.

`MonitorNewItems` gets a fourth member, `newOnes`, whose word on the wire is `new` (Dart cannot name a member `new`). Every member now carries its wire word and `MonitorNewItems.fromWire` reads it; the shared edit in `servarr` and the Sonarr series reader use these, so Sonarr sends and reads exactly what it did.

The Lidarr reader keeps the value on the artist. The edit sheet offers Monitor new albums (All new albums, No new albums, Only newer albums) only when the server sent a value, and sends it when it changed, with the whole record read again and the other fields untouched. The add form offers the same three choices for an artist, the first being the default; an album added together with a new artist does not offer it and the artist keeps the server's own default. The Lidarr write allow-list now names `monitorNewItems` for the artist POST and PUT and refuses any other word. No path is edited and no file is moved.
