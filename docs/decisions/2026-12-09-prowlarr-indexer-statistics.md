---
date: 2026-12-09
title: "Prowlarr indexer statistics: one read of indexerstats, charts by indexer, a link to the indexers list"
---

Issue #517. Prowlarr gets a Statistics screen on its service page, read only, built from the shared statistics
widgets of the other services.

- One new read on the allow-list: `GET api/v1/indexerstats` with `startDate` and `endDate` only. `indexers`,
  `protocols` and `tags` are not sent, and the test refuses them. The period (7, 30 or 90 days) is sent as the
  local start of the first day and the local start of the day after today, in UTC.
- The user agent and host statistics of the answer are not used: they say which application asked, which a phone
  cannot act on. Only the per-indexer records are read.
- The recording `test/fixtures/3.1.0.5799/indexerstats.json` was made on a throwaway Prowlarr 3.1.0.5799 with three
  Torznab indexers (one fast, one that answers in 2.5 s, one made to fail). Names, addresses and host come out of
  the sanitiser redacted. The counts follow Prowlarr's own `IndexerStatisticsService.cs`: `numberOfQueries` counts
  every query event and `numberOfFailedQueries` only the failed ones among them, the same for grabs. So a failed
  query is one of the queries, not beside them: 4 queries of which 1 failed is 4 asked and 25 % failed. The
  failing indexer of the recording shows fewer queries only because Prowlarr backs an indexer off after a failure.
  The failure rate is `(failedQueries + failedGrabs) / (queries + grabs)`.
- `averageResponseTime` upstream averages the timed query and RSS events, not only queries, so the tile says "over
  the queries and feed checks Prowlarr timed". The overall figure weighs each indexer by its queries, an
  approximation, and an indexer with no query is left out of the speed ranking.
- A rate of 10 % or more is "Failing often" and an average response of 2 s or more is "Slow". These are the app's
  words for a screen that otherwise only ranks, not Prowlarr's. Both are said in words and an icon, and coloured
  with the state colours (failed is the Missing red, slow is the Needs attention orange). Below the thresholds the
  indexer is still named, without the warning words. The two thresholds are written on the screen, under the
  heading and in the notes of the failure and response charts.
- The charts are the shared `ChartCard` with `GroupBars`, so each has the table alternative; at most the ten
  biggest are drawn, and the table lists all. Bars of one measure use the first chart colour; only a flagged bar
  takes a state colour, as `docs/design/chart-colours.md` says for a chart about a state.
- The capability is a second interface, `IndexerStatistics`, that the Prowlarr adapter implements beside
  `IndexerSearchProvider`, as `UnmappedFilesEntry` does for libraries. The screen is in the app because it uses the
  shared statistics widgets; the module only reads and names the route.
- A figure opens `/instances/:id/prowlarr/search?indexer=ID`, which opens the Indexers tab with that one indexer and
  a "Show all indexers" button. The indexers board story (#515) can replace the filter by its own.
- A failed read keeps the last data and shows its age with the shared stale notice; a period without use says so.
