---
date: 2026-12-16
title: "Prowlarr torrent results are badged No seeders, Few seeders or Well seeded, can be hidden when dead, and the grab of a dead one warns first (#726)"
---

A torrent that nobody seeds is accepted by Prowlarr and by the download client, so the app reported "accepted" for a download that would never move, and the result list showed seeders as one plain grey line.

- Bands: named constants in `swarm.dart`. `deadSeeders` is 0 (No seeders, red, error icon), `fewSeedersMax` is 4 (Few seeders, 1 to 4, orange, warning icon) and `wellSeededMin` is 5 (Well seeded, 5 and over, green, check icon). The colours are the Missing, Needs attention and Downloaded tones of `ItemStateColors`, so the three themes and true black come from the existing theme; the word and the icon are always shown with the colour.
- Not badged: a result with no `seeders` figure (unknown is not dead), a negative figure, and every Usenet result, even if the answer carried a number. They have no colour and no badge.
- Row: the shared `ReleaseRow` gets an optional `badge` widget, placed first inside its merged semantics so the spoken label starts with the swarm word. Sonarr, Radarr, Lidarr and Readarr interactive search leave it null and are unchanged. The tint and the edge are a wrapper (`SwarmRow`) of the Prowlarr screen only. The Seeders and Leechers lines stay, and the Grab accepted, Sending and Unknown outcome marks keep their words.
- Hide dead: a chip beside the protocol chips of `ResultFilter`, on the device, nothing requested. It hides the No seeders results and says how many, counting only those the other filters would have shown. The sort, including Seeders, is unchanged.
- Grab: the confirmation of a No seeders result adds one line, "Nobody is seeding this result. Prowlarr will accept it but the download may never start.", and the grab is still allowed: the number is the indexer's claim and can be stale. The confirmation of several adds a count line when some of them have no seeders. The grab path and the allow-list are unchanged.
- Bands text: stated once, above the list with the result count, built from the constants, only while the results hold a torrent with a figure.
- Writes: none new; reads: none new. `downloadUrl`, `magnetUrl` and `infoHash` are still not shown or kept.
- Fixtures: the recorded `search_page_1` and `search_mixed` answers, with copies edited in the test (named so) for the 0, 1, 4, 5, missing and Usenet-with-seeders cases.
- Not run: a device, TalkBack on a device, a real tracker.
