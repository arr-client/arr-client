---
date: 2026-12-05
title: "The Sonarr page offers Discover shows only when the profile has a Seerr (#311, #281)"
---

The Sonarr page offers Discover shows only when the profile has a Seerr (#311, #281): the shortcut and the screen are the same Discover as before, and a Discover address that is still opened without a Seerr keeps saying what it needs. The Request button of a Discover card opens the request form of the Seerr that serves the shelf (`DiscoverySource.requestRoute`, null for a source that cannot request, for a Jellyfin source that may come later, and for a show already requested); the card sends nothing itself and the form shows the permission and quota rules. Genre and network shelves are not built: they need three new Seerr reads (`genres/tv`, `discover/tv/genre/{id}`, `discover/tv/network/{id}`) with recorded fixtures of the three pinned Seerr versions
