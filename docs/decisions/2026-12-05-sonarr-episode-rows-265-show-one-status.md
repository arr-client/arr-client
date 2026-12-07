---
date: 2026-12-05
title: "Sonarr episode rows (#265) show one status in Sonarr's `EpisodeStatus` order"
---

Sonarr episode rows (#265) show one status in Sonarr's `EpisodeStatus` order: in queue (percent from the queue item's progress, or Needs attention when the queue item is stuck), grabbed, has file (quality name; marked Cutoff not met), no air date (To be announced), not monitored, missing, not aired yet; each with icon, word and a shared state tone. Markers (premiere, finales, special, cutoff, unverified scene numbering) reuse `calendarMarkers` so the row and the calendar cannot disagree. Scene numbering shows only when the series has `useSceneNumbering` and the episode has both scene numbers. Optional columns (runtime, languages, codecs, release group, custom formats and score, file size, relative path) are kept per profile in `view_preferences` under the library key `episode-columns`, so there is no schema change; the default is file size only. The monitor switch is disabled with a spoken and written reason while the series is unmonitored. A row issues no read of its own: it uses the one `episode` list read and the existing `episode/monitor` and `command` writes
