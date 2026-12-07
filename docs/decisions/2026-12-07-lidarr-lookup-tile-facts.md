---
date: 2026-12-07
title: "A Lidarr result shows the facts the lookup returns, the track count of the monitored release, and no album count"
---

#415. `GET artist/lookup` and `GET album/lookup` already return `artistType`, `disambiguation`, `status`,
`genres`, `ratings`, `albumType`, `secondaryTypes` and `releases` on Lidarr 3.1.6.5079 (the recorded
`artist_lookup*` and `album_lookup*` fixtures), so no request is added. `CandidateFacts` gains
`disambiguation`, `typeLabel`, `trackCount` and `showsContinuing`; the search tile and the add screen draw
them through the same `FactLines`.

- The type is shown as the server names it (Group, Person; Album, Single with secondary types such as
  Compilation joined by commas), because Lidarr sends these words in English and not as codes.
- The track count is that of the monitored release of the album, else of the first release with a count. The
  album lookup has no `statistics`, so this is the only count there is. The artist lookup has no album count
  either (no `statistics` in any recorded artist lookup), so none is shown.
- A disambiguation that is empty, a rating of 0 and a type the server omits (one recorded artist has no
  `artistType`) are left out.
- Artist status is shown as Continuing or Ended with an icon and a word; Sonarr results keep hiding
  Continuing, so `showsContinuing` is set only by Lidarr.
- The facts of a tile are read by TalkBack as one sentence, not as separate fragments.
