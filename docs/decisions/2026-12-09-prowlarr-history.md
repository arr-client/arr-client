---
date: 2026-12-09
title: "Prowlarr history of grabs, queries and failures (#518)"
---

The History tab of the Prowlarr screen reads `GET history` of Prowlarr 3.1.0.5799 and nothing else. It has
its own screen and models in the module, not the shared Activity History, because the shared one is built
for a media item (series, movie, quality, mark as failed), which Prowlarr's events do not have.

Checked on a throwaway Prowlarr 3.1.0.5799 (podman, removed with its volume), with one Newznab indexer that
answered, one that failed a search, and a SABnzbd answer from a stub, all on the stack's own network. The
page, the failed and the empty rows were recorded and sanitised with `tool/sanitize_fixture.dart`. The
filter list stayed closed: only the history fields that are numbers (`elapsedTime`, `queryResults`,
`cached`) and words (`querytype`, `grabmethod`, the sources `Prowlarr` and `Other`) were added, everything
else, the query text, the release title, the download client, the host and the address, is replaced.

`GET history` honours `page`, `pageSize`, `eventType` (1 release grabbed, 2 indexer query, 3 RSS, 4 auth, 5
info), `successful` and a repeated `indexerIds`. The allow list holds exactly these, with the sort fixed to
`date` descending, and no write. A record names its indexer by `indexerId` only; names come from the
indexers the tab already reads, and an indexer Prowlarr no longer lists reads `Indexer 77`.

Each record's `data` holds the typed `query`, `queryResults`, `grabTitle`, `downloadClientName`, and also
`url` and `host`. The URL of a query is the indexer's address with its API key. The app reads none of `url`
and `host`, so no address and no key can be shown, logged or kept. The query is shown as typed, with only
line breaks made into spaces and control characters replaced.

An unknown event kind keeps its raw name, and one with no name reads Unknown event; neither can be chosen as
a filter. A row is green for a search that worked, purple for a grab, grey for RSS, sign-in and info that
worked, and red for any failure, with the word Succeeded or Failed written as well.

A failed read of the first page keeps nothing to show and offers a retry; a failed refresh keeps the events
read with their age; a failed next page keeps the events and offers a retry of that page.

Not run: no event of kind RSS, sign-in or info was produced by the stack, so those kinds were checked with
edited rows only, and no screen was tried against a real server.
