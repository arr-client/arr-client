---
date: 2026-12-05
title: "Sonarr statistics (#279) are computed on the phone from `GET series` (already read for the librar..."
---

Sonarr statistics (#279) are computed on the phone from `GET series` (already read for the library), `calendar` and `history/since` for a 90-day window read once per visit; the 7, 30 and 90 day views slice that window, 90 days is drawn in weeks. Unaired and unmonitored episodes are one slice because the series list cannot tell them apart; size by file quality is not drawn because it needs one `episodefile` read per series; charts are plain widgets with no charting package, each with a sentence and a table toggle
