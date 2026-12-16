---
date: 2026-12-16
title: Lidarr artist and album pages show tracks on disk as a bar with words
---

The artist and album pages draw the tracks on disk as a bar under the header with the sentence "N of M tracks on disk", as Readarr's author page does for books. The bar is the Downloaded tone when every track has a file and the Partly downloaded tone otherwise; it is hidden from TalkBack and the sentence carries the meaning. Both are hidden when there are no tracks.

The artist uses `statistics.trackCount` as the library tile does; the album uses `totalTrackCount`, or `trackCount` when that is zero, as its old fact row did. The "Tracks on disk" fact row is removed, since the sentence says the same. Nothing new is read or written.
