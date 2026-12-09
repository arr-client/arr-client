---
date: 2026-12-09
title: "Prowlarr search sends a limit, says when it was cut off and offers the next page on a tap (#532)"
---

## Decision

The search sends `limit=100` on `GET api/v1/search`, and the next page, only when the user taps for it, adds `offset`. Tried on a throwaway `lscr.io/linuxserver/prowlarr:3.1.0.5799-ls170` container with two fake Torznab indexers (a script of my own, outside the repository, with 250 results each and a capability limit of 50 by default and 100 at most), read from the requests the fakes received:

- Without `limit`, Prowlarr answered 100 results per indexer, whatever the indexer's own default said. `limit=0` gave the same 100. So the cap that was silently in force before this change is 100 per indexer.
- `limit` reaches the indexer as `limit=` and is not capped by Prowlarr: `limit=500` returned all 250. The app still asks for 100, the old cap, so a search costs what it did before.
- `offset` reaches the indexer as `offset=`, counted in results and not pages: `limit=20&offset=20` returned results 20 to 39, and `limit=100&offset=300` (past the end) returned an empty list.
- Both are applied to each indexer separately. With two chosen indexers a page of `limit=20` returned 40 results, 20 from each. So a page is cut off for an indexer, not for the search, and the answer carries no total and no "more" flag.
- Prowlarr lists `supportsPagination` per indexer on `GET api/v1/indexer`; Prowlarr's own Torznab indexers say true.

A search is cut off, for an indexer, when it sent the whole limit (100 or more results in that page). The list then says which indexers did and that the list may be cut off. The next page is offered only for those indexers that are cut off and that Prowlarr says support pages (`supportsPagination`, now read into `Indexer`). Where the indexers could not be read, or none of the cut-off indexers supports pages, the note says so and no button is shown, because an indexer that ignores `offset` would send the first page again.

The button asks for the next page of those indexers only (`indexerIds` is set to them), once per tap, with `offset` one limit further than the page before. The note beside it says that it asks only those indexers again and may count against their limits, and that nothing is asked until the button is pressed. Nothing pages by itself: not when the list reaches its end, not on a timer, not when the page is shown. A next page appends to the results already shown and leaves out a result with a guid and indexer already shown. If a next page fails, the results stay with the usual notice and retry, which repeats the first search. The list of indexers is read only when a search was cut off (Prowlarr's own data, no indexer is asked), so opening the screen reads nothing more than before.

The allow-list admits `limit` only as `100` and `offset` only as a multiple of 100 up to 10000, and both only on the search read. `IndexerSearchProvider.search` gained `limit` and `offset`; the adapter sends `offset` only beside a limit and only above 0, and refuses a limit below 1 or an offset below 0 without asking.

Fixtures `search_page_1.json` and `search_page_2.json` (two results from each of two indexers, recorded with `limit=2` at offset 0 and 2) and `indexer_paging.json` of 3.1.0.5799 were recorded from that container and went through `tool/sanitize_fixture.dart`; the container and its volume were removed. The widget tests build their full pages from records of `search_page_1.json`, and flip `supportsPagination` in `indexer_paging.json` for the indexer that offers no pages.

An indexer that caps its own answer below 100, or whose results Prowlarr filters by category or removes as duplicates, can be cut off without the app detecting it: the footer speaks only when an indexer sent a full 100.
