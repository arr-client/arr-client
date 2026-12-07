---
date: 2026-12-07
title: "A Lidarr search whose album lookup fails still shows the artists, and says which part failed (#426)"
---

Lidarr's album lookup depends on the public metadata service, which answers 503 for some terms while the artist
lookup works (2 of 8 terms tried, both versions). The combined search used to fail as a whole.

- `LidarrLookupAdapter` implements a new `PartialLookup` (in `packages/core`): `lookupFound` returns the
  candidates of the half that answered, with the failure and the kinds that failed. When both halves fail the
  search fails as before, with the first failure. `lookup` returns the same candidates without the notice, so
  the import of existing folders and discovery keep working on what was found.
- The search screen asks through `lookupFound`, which falls back to `lookup` for every other service. A
  partial answer shows its results and the failure banner of the service, worded "Albums of {service} could not
  be searched" instead of "{service} could not be searched", with the retry button of the banner. A retry asks
  the service again and keeps the results shown.
- Nothing is sent that was not sent before; adding an artist by `lidarr:<MusicBrainz id>` is untouched.
