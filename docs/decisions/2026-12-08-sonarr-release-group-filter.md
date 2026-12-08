---
date: 2026-12-08
title: "Sonarr library filter by release group (#259) reads the series list, not the episode files"
---

Release groups were left out of #259 because `GET api/v3/episodefile` needs a `seriesId`, one request per series. That is not needed: `GET api/v3/series`, which the library already makes, carries `statistics.releaseGroups` for each series, and it is in the recorded fixtures of 4.0.0.748, 4.0.20.3014 and 5.0.0.3041. Sonarr's own custom filter reads the same field. It is one more facet of the shared `LibraryOrdering.facet` model (`releaseGroup`), so the sheet, the chip row, saved filters and the rule for a value that vanished apply unchanged: a series matches any of the chosen groups among its files, a series with no files or no named group has none, and no request or allow-list entry is added. This replaces the "Not built: release groups" part of the decision of 2026-12-07. It is offered for Sonarr only; the story is about Sonarr.
