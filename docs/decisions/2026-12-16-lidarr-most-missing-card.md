---
date: 2026-12-16
title: "Lidarr Statistics lists the ten monitored artists with the most missing tracks (#705); unmonitored artists are left out and counted in the footer"
---

The per-artist gap (`trackCount - trackFileCount`) was already worked out for the missing-tracks total in `MusicStats.of` and thrown away. The "Most missing" card keeps it.

- Rule: an artist is listed when it is monitored and its gap is above zero. An artist with no tracks, no gap, or more files than tracks has no gap and is not listed. Ranked by gap, biggest first, ties by title; ten rows at most. No card when no monitored artist has a gap.
- The headline "Missing tracks" total of Statistics counts every artist, monitored or not, as it did before; this story does not change it. The Home tile count (#678) reads the server's wanted list, which is monitored only. So that the card never seems to disagree with the total, its footer says that only monitored artists are listed and, while unmonitored artists have missing tracks, how many missing tracks they hold. A test proves that the gaps of the listed artists plus that count equal the headline total, on constructed libraries and on the recorded artist lists of Lidarr 3.1.6.5079 and 2.0.7.3849.
- Row: the artist's name, a chip "N tracks missing" in the Missing tone with the Missing icon and the words, "P% of its tracks", and a bar of missing over all the tracks of that artist in the Missing accent. State is never colour alone. A row opens the artist page by the module's own detail route; the card offers Show as table (name, missing tracks, share).
- Cost: none. The artist list is already read for Statistics, so there is no new read, no write, no fixture and no change to the allow-list.
- Not run: a device, TalkBack on a device, a real library.
