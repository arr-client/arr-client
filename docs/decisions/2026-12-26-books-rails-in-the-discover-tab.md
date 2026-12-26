---
date: 2026-12-26
title: "The Discover tab shows the books rails for a profile with a Readarr service and no Seerr"
---

The Discover tab (#861) was offered when a service had the discovery capability (Seerr) and, since #868, when a Lidarr service had a library. A profile with Readarr and no Seerr had no tab, and Discover books (#866) was reachable from the Readarr page alone.

- **The tab is offered** when any service has discovery, or has a music library (`musicDiscoverInstanceId`), or when a service of the books category has a library that offers shelves (`bookDiscoverInstanceId`). Requests and Issues tabs are unchanged and still need Seerr permissions.
- **Seerr wins.** With Seerr present the Browse tab is the Seerr rails; the books rails stay on the Readarr page. Mixing them would make a long page with two meanings of Discover.
- **One Readarr.** With two Readarr services the tab shows the first, in the order of the profile; the other is reached from its own page. No picker is built until someone has two.
- **Lidarr and Readarr, no Seerr.** Both are reachable. The Browse tab shows a Music and Books choice (two buttons, one selected, with icon and word) above the rails, opens on Music, and shows one set of rails at a time. The choice is not remembered across visits. With only one of the two there is no choice.
- **Same rails, same honesty.** The tab body is the same widget as the Discover books page (`BookDiscoverBody`), so the windows, the Read at stamp, failures with Retry, the artwork-off rule and large text are those of the page. The genre chip label now wraps inside the chip at large text; it did not before.
