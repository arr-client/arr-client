---
date: 2026-12-16
title: "The collection strip leaves out the states of a library saved more than a day ago and always keeps the current movie (#698)"
---

The strip of a collection on a movie page takes the state of each library movie from the library list saved on the phone. A list saved more than 24 hours ago (`libraryStatesMaxAge`, the age of the saved list, `Cached.fetchedAt`) no longer colours the movies: each of them reads **In your library** with the neutral icon, and a line under the strip says that the saved library is more than a day old and that opening the Library refreshes it. The states of movies that are not in the library (Missing, Unreleased, On the exclusion list) and the state of the movie of the page come from the collection read and the page itself, so they stay. Opening a movie of the strip is unchanged. This adds no read: the states are left out rather than refreshed, because a refresh would read the whole library for a side section.

The limit of 40 movies is applied after the movie of the page is considered: when that movie sits past the 40th, the strip shows the first 39 movies and the movie of the page, in the order Radarr lists them, so **This movie** is always in the strip. The count of the movies beyond the strip is still the total minus the movies shown.

Limit: while the saved library is old, a movie that was deleted from the library since the last refresh still reads **In your library**, and a tap on it finds it missing and says so. Opening the Library refreshes the saved list.
