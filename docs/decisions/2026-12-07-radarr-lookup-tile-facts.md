---
date: 2026-12-07
title: "A Radarr result shows the facts the lookup returns, with one rating and its site, and leaves out what is zero or empty"
---

#354 item 19. `GET movie/lookup` already returns year, runtime, studio, certification, genres, status and
`ratings` on Radarr 5.6.0.8846 and 7.0.3.10918 (the recorded `lookup_term` and `lookup_tmdb` fixtures of
both), so no request is added and no field is invented. `CandidateFacts` in `packages/core` gains
`runtimeMinutes`, `studio`, `certification`, `movieStatus` and `ratingSource`; `readCandidate` fills them and
the search tile and the add screen draw them through the same `FactLines` as a series.

- A runtime of 0, an empty studio, a null certification, an empty genre or a rating of 0 is left out; the
  fixtures show the server sends these for a title it knows little about (an announced movie has year 0,
  runtime 0, no studio).
- The rating is one, because the tile has room for one: IMDb, else TMDb, else the first other source with a
  value above 0 in the order the server sent. The site is named so that the number is not read as the
  series rating of ten. A value above 10 (Metacritic, Rotten Tomatoes) is shown without a decimal.
- The release status is a chip with an icon, a word and a colour from `ItemStateColors` (To be announced and
  Announced: unreleased, In cinemas: on air, Released: unmonitored), the mapping of the movie page header.
  Deleted and unknown show nothing.
- "Already in the library" is the existing "In {names}" line; it is not repeated as a fact.
- The info link of a movie result is its TMDb page.
