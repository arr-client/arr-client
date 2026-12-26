---
date: 2026-12-26
title: "The Discover tab shows the Radarr import list rail for a profile with a Radarr service and no Seerr"
---

The Discover tab was offered when a service had the discovery capability (Seerr) and, since #868, when a Lidarr service had a library. A profile with Radarr and no Seerr had no tab, and the From your import lists rail (#692) was reachable from the Radarr page alone.

- **The tab is offered** when any service has discovery, or has a music library (`musicDiscoverInstanceId`), or when a service of the movies category has a lookup that implements `ImportListMovies` (`movieImportListInstanceId`). A Radarr that cannot read import lists adds no tab. Requests and Issues tabs are unchanged and still need Seerr permissions.
- **Seerr wins.** With Seerr present the Browse tab is the Seerr rails and the import list rail stays on the Discover movies page of Radarr, where it already comes first.
- **One Radarr.** With two Radarr services the tab shows the first, in the order of the profile; the other is reached from its own page.
- **Radarr and Lidarr, no Seerr.** Both are reachable. The Browse tab shows a Movies and Music choice (two buttons, one selected, with icon and word) above the rails, opens on Movies, and shows one set of rails at a time. The choice is not remembered across visits. With only one of the two there is no choice.
- **Same rail, same honesty.** The tab body reads the same `importListRailProvider` and draws the same `ImportListMoviesRail`, so the placeholder, the failed read with Retry, the old read with Add switched off and its reason, the artwork-off rule, the 40 poster limit and large text are the ones already tested for #692. Pull down reads the lists again.
