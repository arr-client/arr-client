---
date: 2026-12-17
title: "Lidarr Recently added reads history pages until it holds ten albums, at most five (#779)"
---

Lidarr records one `trackFileImported` event for each track, so the one page of 50 events that Recently added read held about four albums of twelve tracks. The read now takes more pages of the same request, one after the other, and folds them to one tile for each album.

**Stop rule.** Page 1 is read as before. After each page the read stops when the albums found so far reach 10, when the page holds an event older than 7 days, when the page was the last one the server holds, or after page 5. The caps are in `RecentReading` (`items: 10`, `within: 7 days`, `maxPages: 5`), given by the Lidarr adapter only: Radarr, Sonarr and Readarr import one event for each movie, episode or book file and still read one page. Ten albums is what the Music page shows (`dashboardCardLimit`) and 7 days is its window (`newForYouDays`). Five pages of 50 events is 250 tracks: three requests for ten albums of twelve tracks, the cap for a box set. More would be a storm of requests on a phone for a list of ten tiles; the cap is a request count, not a guess of the albums.

**Order and duplicates.** The events of every page are folded together: the newest event of an album gives its time, so an album whose tracks fall on two pages is one tile at the time of its newest track, and the list is in the order of that time. The read keeps every album it found, so it can hold a few more than 10 (the page that reached 10 ends inside an album).

**Honest about what was not read.** The list carries how it ended: complete, capped (the fifth page was read, fewer than 10 albums were found, nothing older than 7 days was met and the server holds more) or interrupted (a later page failed). A capped or interrupted list shows "Showing the latest N albums. Older albums are not shown." under the tiles, N being the albums shown. An interrupted list also shows the usual stale notice with the age, the failure and **Retry**, and keeps the albums read; it is never an empty list and never "Nothing has been added yet". A failure of the first page is a failure of the read, as before. The Home section shows at most 5 albums for each service and the Music page up to 10 cards; the line says how many are shown, not how many were read.

**No new traffic.** The read happens where it did: when Home or the Lidarr page opens, on pull down, on Retry and on the existing 1 minute retry of a failed notice while it is shown. No new timer, no polling when not shown, no write. At most 5 requests for each read.

**Where the state travels.** `ImportedItem` lists do not change for other services. The Lidarr read returns a `RecentImports` (a list of `ImportedItem` with a coverage and the failure that cut it), so `recentlyAdded()` and the notifier keep their types.

**Tests.** The recorded history has 5 events, so the pages are edited copies of a recorded row (new ids, album and dates), named so in the tests, for 3.1.6.5079 and 2.0.7.3849. Widget tests cover Home and the Music page at 320 dp, text from 100% to 300% in steps of 25% and the three themes.
