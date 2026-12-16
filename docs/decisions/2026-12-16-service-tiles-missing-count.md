---
date: 2026-12-16
title: "The Home tile of Sonarr, Radarr, Lidarr and Readarr counts what is missing, in red (#678); the exclusion in the tiles design is reversed"
---

`docs/design/service-tiles.md` left the missing count out because reading the wanted lists for a tile "would be a new heavy read". That reason does not hold: `LibraryCommands.missingCount()` is already built for the four services and is a read of `wanted/missing` with `pageSize=1` that takes `totalRecords`, the same cost as the one-row reads of Bazarr's wanted lists that its tile already counts.

- Built: a counter "N missing" (red, the missing icon of `ItemStateColors`, the words) on the tile of an instance whose module offers `LibraryCommands`, shown only while N is above zero. Bazarr's tile says "No movies without subtitles" in green at zero; this one shows nothing at zero, as the story asks, so a tile with nothing to find stays quiet.
- Cost: one read for each instance, in a provider of its own (`missingBoardProvider(instanceId)`), so a slow or unreachable service never holds up another tile or this one. It is read when the tile first shows and again by the pull-down on Home (`reloadBoardCounts`), not polled. The read uses the connection's own timeout as every tile read does.
- Failure: a read that fails leaves the counter out (not a red 0) and adds nothing to the tile's status or any error; a service that cannot be reached already shows Problem from its connection and its other reads. Until the answer comes the tile says "Missing: loading" and a screen reader leaves it out. The spoken label of the tile includes "12 missing".
- Recordings: the read is `library_missing_count` in the fixtures of Sonarr 4.0.0.748, 4.0.20.3014 and 5.0.0.3041, Radarr 5.6.0.8846 and 7.0.3.10918, Lidarr 2.0.7.3849 and 3.1.6.5079, and Readarr 0.4.18.2805 and 0.4.21.182, tested in each module's `library_commands_test.dart`. Nothing new was recorded and no server was started. Writes: none; the allow-list is unchanged.
- Not run: a device, TalkBack on a device, a real server with a large library.
