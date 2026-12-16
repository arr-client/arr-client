---
date: 2026-12-15
title: "The warning for servers Seerr cannot reach stays: Seerr 3.5.2 sends it only on a cold cache, Jellyseerr and Overseerr never (#639)"
---

Round 1 stopped Radarr, made a request and read the failed list, and no real server named Radarr as unreachable. The cause was found by reading Seerr v3.5.2 and Jellyseerr v2.7.3 and then on a throwaway stack (Jellyfin, one Radarr, Seerr 3.5.2), by raw HTTP only.

- Seerr 3.5.2 builds `serviceErrors` (`radarr` and `sonarr`, each a list of `{id, name}`) on `GET request`. A server is listed only when its quality-profile call throws. That call is cached in memory for 3,600 s, so a server that answered within the hour is never listed, and the cache is empty after a restart of Seerr.
- With Radarr stopped and a warm cache the request became `failed` and `serviceErrors` was empty. After a restart of Seerr, with Radarr still stopped, the first read of `request?filter=failed` named the server. `requests_failed_cold_cache.json` and `requests_failed_warm_cache.json` (3.5.2) are those two reads, sanitised with `tool/sanitize_fixture.dart`; the name is replaced, no host is kept.
- Jellyseerr 2.7.3 reads the same profiles but its response has no `serviceErrors`, and Overseerr 1.35.0 has none either.

Decision, taken by the owner's default: keep the warning for Seerr. It names the server by its name and appears whenever Seerr says so; the app does not try to provoke a cold cache, and offers no notification for it. A device check must restart Seerr after the server is stopped and before the app reads.

Tests: `board_test.dart` reads the cold recording (the warning names the server, in the board and in the health read), the warm recording (none), a Jellyseerr 2.7.3 recording and an Overseerr 1.35.0 recording (none). Not run: Overseerr against a real server, a Sonarr or 4K server, waiting the 3,600 s for the entry to expire, the app on a device.
