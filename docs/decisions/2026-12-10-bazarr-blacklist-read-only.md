---
date: 2026-12-10
title: "Bazarr blacklist tab: read only, from a closed model, movies in one read"
---

Issue #549. A Blacklist tab on the Subtitles page lists the subtitles Bazarr was told never to use again. Read only.

- Reads: `GET api/episodes/blacklist` with `start` and `length`, and `GET api/movies/blacklist` with no query. The
  allow-list permits exactly these. Every write (`POST`, `DELETE` of one entry or of all) and every other query is
  refused; adding and removing are the owner decision of #552 and are not part of this.
- Bazarr 1.6.2, recorded: `movies/blacklist` answers `500 Internal Server Error` when it is given `length` above zero (its
  source applies `limit` to a result it already ran), so the movie list is asked for with no paging and comes whole.
  `episodes/blacklist` pages normally. Neither answer has a `total`, so the episode list says there may be more when a
  page is full, and the next read of an empty page ends it.
- Closed model: title, the series or movie id, language, provider and the two time texts. `subs_id` (the provider's
  identifier of the subtitle) and any other field are dropped when the answer is decoded, so they cannot reach the screen,
  the log or a cache. Bazarr sends no file path on this endpoint and the app reads none.
- The episode answer carries the series id but no episode id, so an episode entry opens its series, not the episode.
- The language is worded with the existing labels (forced, hearing impaired); the time is Bazarr's own text and the
  parsed time. The tab says in a note that the blacklist is changed in Bazarr. Nothing is stored on the device.
- The fixtures are recordings of Bazarr 1.6.2 (a throwaway container with a Sonarr and a Radarr, each with one title; the
  blacklist rows were inserted into its database because adding one through the API needs a real subtitle file on the
  disk), sanitised by the fixture sanitiser, which redacts the titles, providers and `subs_id`. Containers and volumes
  were removed. There is no recording of 1.5.x; its source for these endpoints is the same.
