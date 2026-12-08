---
date: 2026-12-08
title: "Lidarr says nothing about searching before 2.6.3, reads a web url as a cover, and calls a waiting artist Unreleased (#448, #449, #452)"
---

Wanted offers the order by last search, and a row without a time reads "Never searched", only when the detected Lidarr version is 2.6.3.4389 or later. The albums of an older server have no `lastSearchTime` at all, and a missing value cannot be told apart from "never searched" by the answer itself, so the version decides, as it does for Radarr. 2.6.3.4389 is the first release with the field in Lidarr's album resource (upstream commit 3381ffc311, "New: Last Searched column on Wanted screens"); it was read from the source and only 2.0.7.3849 and 3.1.6.5079 were run. An instance whose version is not known yet is treated as older.

An image with no `remoteUrl` and an http or https `url` is read as a remote cover. Lidarr 2.0.7 sends the album embedded in a queue or history record this way, with the address the newer server puts in `remoteUrl`. A `remoteUrl` that is a web address still comes first, and it is loaded under the same rule as every other public artwork, without the server's credentials.

An artist that wants no track (`statistics.trackCount` is 0) and has a `nextAlbum` after today is Unreleased, even when its `lastAlbum` is out. This adds to the album state decision of 2026-12-07 (#411), which read a past `lastAlbum` as released: Lidarr 2.0.7 names an unmonitored older album as `lastAlbum`, which 3.1.6 does not. The recording `artist_waiting_unreleased.json` of 2.0.7.3849 holds this case; the announced album was made by moving its release date ahead in the throwaway server's database.
