---
date: 2026-12-05
title: "New-episode markers (Sonarr)"
---

New-episode markers (Sonarr): a series is new by the files it gained since it was last opened (seen state is a local table `seen_series`, schema 4, never exported); the marker clears after the series has been open 2 seconds; a series never opened is new only if added within 7 days, so the first run does not mark the whole library; the count comes from `statistics.episodeFileCount` and the episodes shown as new are the files added last; "Caught up" is Downloaded with nothing new
