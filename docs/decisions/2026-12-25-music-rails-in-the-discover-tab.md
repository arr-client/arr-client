---
date: 2026-12-25
title: "The Discover tab shows the music rails for a profile with a Lidarr service and no Seerr"
---

The Discover tab (#861) was offered only when a service had the discovery capability, which only Seerr has. A music-only profile had no tab, and Discover music (#867) was reachable from the Lidarr page alone.

- **The tab is offered** when any service has discovery, or when a service of the music category has a library (`musicDiscoverInstanceId`). Requests and Issues tabs are unchanged and still need Seerr permissions.
- **Seerr wins.** With Seerr present the Browse tab is the Seerr rails; the music rails stay on the Lidarr page. Mixing the two would make a long page with two meanings of Discover.
- **One Lidarr.** With two Lidarr services the tab shows the first, in the order of the profile; the other is reached from its own page. No picker is built until someone has two.
- **Same rails, same honesty.** The tab body is the same widget as the Discover music page (`MusicDiscoverBody`), so the rail windows, the Read at stamp, failures with Retry, the artwork-off rule and large text are the ones already tested there.
