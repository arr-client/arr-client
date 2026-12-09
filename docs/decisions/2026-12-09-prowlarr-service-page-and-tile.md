---
date: 2026-12-09
title: "Prowlarr service page and Home tile: indexers on, paused and off, queries and grabs of the last 24 hours"
---

Issue #519. Prowlarr gets a board on its service page and the same counts on its Home tile. Read only.

- The counts come from reads the app already has: `GET indexer` and `GET indexerstatus` (the indexers list) and
  `GET indexerstats` (statistics, #517), with the health the page and tile already read. Nothing is sent when the
  page or Home opens, and one read of each serves the page and the tile (shared Riverpod providers by instance).
- Only an instance whose module offers indexer search is read, so there is no request for other services.
  A pull to refresh or a return to Home reads them again only if a page or tile is showing them.
- Indexers on: enabled and not paused. Paused: enabled with a pause that has not ended (`disabledTill` in the
  future), as the Indexers tab words it. Off: not enabled, even if a pause is on record.
- Colours are the shared status ones: Turned on is Downloaded green, Paused after failures is Needs attention
  orange, Turned off is Unmonitored grey; each with its own icon and its words, on the page and on the tile.
- "The last 24 hours" is a rolling window: the figures of `indexerstats` from 24 hours before the moment of the read up to
  that moment (`startDate` and `endDate` in UTC), not a calendar day. It is read once per load and not keyed on the
  clock, so the page and tile do not read again as time passes; pull to refresh or a return to Home moves the
  window. Queries are counted as the Statistics screen counts them (#517). A pause that ends is re-evaluated at
  every rebuild, which a refresh causes.
- A count that could not be read is not shown (page and tile); a count read earlier stays with the shared stale
  age notice and a retry. On the tile a failed read makes the status Problem, as for the other services.
- Prowlarr now has counters of its own, so its "problems" counter follows the general rule (shown once there is
  one) instead of always; the health messages are listed on the page.
- Shortcuts: the page already offers Indexer search (the Search and Indexers tabs) and Statistics (#517). History
  is offered through the shared History shortcut when the History story (#518) lands; no separate Search or
  Indexers entry is added, as the tabs live on one screen.
