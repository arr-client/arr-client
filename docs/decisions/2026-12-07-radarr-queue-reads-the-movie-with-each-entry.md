---
date: 2026-12-07
title: "The Radarr queue asks for the movie with each entry and names the movie, not the release (#405)"
---

`RadarrApi.queue` sends `includeMovie=true`, which was already on the read allow-list for `api/v3/queue`, so no new parameter was added. Each record's embedded `movie` is mapped to `QueueMovie` (title, year, poster images) in `packages/modules/radarr/lib/src/models/queue_record.dart`, and the indexer, added, estimated completion, languages, custom format score and output path to `QueueDetails`, with the movie title in the existing title field. The recorded queue fixtures of 5.6.0.8846 and 7.0.3.10918 were taken without `includeMovie` and have no `movie` object; the contract tests embed the recorded movie record of the same version (the same movie resource) when the request carries `includeMovie=true`. The indexer, languages and score come from fields the recorded queue records contain. An entry without a movie (movieId 0) keeps the release name and shows no poster.

The row, the Downloading block and the details screen use `queueName` (movie with year, else the release) and `queueImages`; the release name stays as a second line. Download-problem notices carry a `subject` (the movie) so the notification names the movie where it is known; an import names the movie when the history record carries it. The "needs attention" rule stays `QueueEffect`. Tapping a problem still opens the queue, not the single entry.
