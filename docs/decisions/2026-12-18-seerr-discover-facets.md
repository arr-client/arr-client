---
date: 2026-12-18
title: Seerr Discover browses by genre, studio and network, opened from a Genres chip or a title page
---

Seerr's own Discover lists a genre, a studio or a network through the adapter calls that already existed (`genres()` and `browse()`). The parity row that said this was done had only the adapter behind it.

Genres: a Genres chip under the five category chips shows or hides two rows, Movie genres and Series genres. Nothing is read until the chip is opened; then `genres/movie` and `genres/tv` are read one after the other, once each, and kept for the screen (the names that put two genres on a row come from the same lists, so a list read for the rows is not read again). A row that fails says so with Retry for that row and leaves the five categories alone; a 404 or 400 says "This server does not offer this list" with no Retry, the wording of the shelves. The lists are the server's, shown whole.

Listing: choosing a genre lists `discover/{movies|tv}/genre/{id}` page by page with the same rows or poster grid, the same request-state chip (word, icon, colour), the same Show more and the same refresh; the search box is cleared, the genre is a selected chip in its row and a selected chip "Genre: name" (or "Studio: name", "Network: name") beside the Genres chip returns to the five lists. A category chosen afterwards, or a search, leaves the facet. Requests stay sequential: one page at a time, never a request per row beyond the per-title state read the rows already make.

Title page: genres, the studios of a movie (`productionCompanies`) and the networks of a series (`networks`) become 48 dp buttons that push Discover with the media type, the kind, the id and the name in the address. The page parses them back and refuses a kind that does not fit the type (a studio for a series, a network for a movie), an id that is not a number, or a missing name, and then shows the usual lists. Names are cleaned of control characters and cut to 60 characters, and at most 24 of each kind are kept. The pushed Discover has its own state, separate from the one under it.

The hide switch ("Hide what is available or requested") applies to a genre, studio or network list exactly as it does to the five lists, because the app applies the server's flags to any list of titles the screen shows except a search. This is a choice made here, not a finding: whether the Seerr web page applies the flags on its genre, studio and network pages was not checked in its source or in a browser, and the switch can be turned off.

Fixtures: the six answers (`genres_movie`, `genres_tv`, `discover_movies_genre`, `discover_tv_genre`, `discover_movies_studio`, `discover_tv_network`) are recorded for Seerr 3.5.2, Jellyseerr 2.7.3 and Overseerr 1.35.0, and the contract tests decode them for all three. What was not verified: the studios and networks of a title are recorded only in the 3.5.2 and 2.7.3 title answers, and the recorded Overseerr 1.35.0 title answer holds no genres, studios or networks, so on Overseerr a title page shows no such chips from that recording; the Genres chip on Discover works on all three. No screen was run on a device or with TalkBack.

No write is added; the allow-list is unchanged.
