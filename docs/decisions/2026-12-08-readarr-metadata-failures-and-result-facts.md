---
date: 2026-12-08
title: "Readarr errors and empty answers name the metadata source as a possible cause; search results show the facts the server sends (#479)"
---

Asked of throwaway containers of Readarr 0.4.18.2805 and Bookshelf 0.4.21.182 with their default metadata
addresses, on 2026-12-08 (removed afterwards). These answers depend on outside services and may differ on
another day. `api.bookinfo.club` did not resolve; Bookshelf's name search failed because `api.bookinfo.pro`
refused the search (403), while some of its lookups by id and name still answered.

| Request | Readarr | Bookshelf |
|---|---|---|
| Search by name | 200 `[]` | 503 with a `message`; one name answered with results |
| Search by `work:` or `author:` id with the source failing | 503 with a `message` | 200 `[]` for an id the source does not know |
| Add with the source unreachable | 500 with a `message` | not reached |
| Add of an id the source does not know | not tried | 400 "An author with this ID was not found" or "A book with this ID was not found" |

The error bodies are 5 to 10 KB (a stack trace), above the size from which the app quotes a server's message,
so the app showed only the status.

So:

- A search or an add that the server answers with an error whose body is JSON with a `message`, or with the
  "with this ID was not found" refusal, is followed by "The server's metadata source may be the cause. The
  library, queue and history still work." An error page without that shape (a proxy), no connection, a refused
  key and a refusal of the add choices are not. Reads of root folders, profiles and authors during an add are
  not either: they do not ask the metadata source.
- An empty answer is explained, with a link to the wiki, when a Readarr server's whole answer was empty, or
  when a lookup of one item by id came back empty. A tab that is empty while the same server found something
  on the other tab says only that nothing was found, and so does a tab that has results from another server.
- Book results show series and position (`seriesTitle`), rating out of five, disambiguation, genres and pages;
  author results show disambiguation, rating and status. A rating of 0 and empty fields are left out.
- The failure types `NotFound`, `Validation` and `ServerError` carry an optional hint, as `AuthFailed` did,
  and a lookup that can explain itself is an `ExplainedLookup` with a note and a help page.

The metadata address is not read or changed by the app (FR-019). No screen was tried against a real server.
