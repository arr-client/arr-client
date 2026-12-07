---
date: 2026-12-07
title: "Discover offers genre and network chips that open one extra shelf, read-only"
---

Issue #311. Discover shows gets a Browse strip of chips: the genres Seerr lists (GET genres/tv) and a fixed list of networks;
Discover movies gets the genres (GET genres/movie) and a fixed list of studios. Picking a chip opens one shelf at the top that
reads discover/tv/genre/{id}, discover/tv/network/{id}, discover/movies/genre/{id} or discover/movies/studio/{id}. Picking the
same chip closes it; only one is open at a time. The shelf keeps the rules of the others: titles of the other media type and
titles Seerr lists as available are left out, the library is subtracted, a failure has its own Retry.

The six reads are added to the Seerr allow-list by exact path, GET only, with the page parameter, and each has a contract
test against fixtures recorded from Seerr 3.5.2, Jellyseerr 2.7.3 and Overseerr 1.35.0 (throwaway containers, a user row
inserted in the fresh database and the server's own API key used to read). The recorded answers are identical across the three
versions. The networks and studios are a fixed list because Seerr has no endpoint that lists them; the ids are TMDB company and
network ids, and a name Seerr returns is never needed for them. The genre list is read on every screen open and kept for the
shelf cache time; if it cannot be read the strip says so and offers Retry instead of showing only the fixed list.
