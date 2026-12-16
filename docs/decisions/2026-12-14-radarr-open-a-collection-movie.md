---
date: 2026-12-14
title: "A movie of a Radarr collection that the library has opens its movie page, found by its TMDb id in the library read (#654)"
---

`docs/product/radarr-parity.md` has no Partial or Missing row; the leftovers named in the Notes were read for one that is client-side and safe. Opening a movie of a collection from the collection is the one (a collection tag, root folder and quality profile edit are out of scope, delete of an extra file is a write that needs an owner decision, and year, root folder and saved filters were already built).

- **Evidence.** The recorded `collection` (Radarr 5.6.0.8846 and 7.0.3.10918, decision 2026-12-07) lists each movie with `tmdbId`, `isExisting` and `isExcluded`, and no library id. The recorded `movie` of both versions has `id` and `tmdbId`; `tmdbId` 862 of the collection is library movie 8. No new fixture was recorded and no server was started: the fixtures already hold the evidence.
- **How.** A tap on a movie that `isExisting` calls `RadarrCollections.libraryMovieId`, which reads `GET movie` (a read already allowed; no query, no write, no allow-list entry) and matches `tmdbId`. A match opens `radarr/movies/<id>` through the router. No match says "This movie is not in the library any more." and stays; a failed read says why; a second tap while the read runs is ignored. A movie that is not in the library, or is on the exclusion list, is not tappable.
- **Why the whole library read.** `GET movie?tmdbId=` would need a new fixture and a new allow-list entry for a case the one read already answers; the owner's library is one unpaged `GET movie` already, so a tap costs what opening the library costs.
- **Look.** A chevron, a minimum 48 dp row and the spoken hint "Opens the movie page" on a movie in the library. No new colour; the state chip is unchanged.
- **Dependency.** The Radarr module now depends on `go_router`, as the Sonarr, Readarr and Seerr modules do.
- **Tests.** Contract tests on both versions (found by TMDb id with one plain `GET movie`; not found). Widget tests: opens page 8; a movie not in the library makes no read; the library no longer having it; a failed read; a second tap sends one read; the row at 320 dp with 200% and 300% text in the light, dark and true black themes. Each test was mutated and failed.
- **Not run.** Nothing was run against a server or on a device.
