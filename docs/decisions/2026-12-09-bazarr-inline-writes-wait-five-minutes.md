---
date: 2026-12-09
title: "Bazarr searches, downloads and synchronizations wait up to five minutes (#543)"
---

**Correction, 2026-12-10 (the real-server round of #554, [release checks](../release-checks/bazarr-against-real-servers.md#bazarr-against-real-servers)).** The text below, kept as history, says Bazarr 1.6.2 runs these writes inside the request. It does not. Bazarr 1.6.2 queues a job and answers `204` in 2 to 20 ms; the work finishes in Bazarr a second later, or fails there ([#569](https://github.com/arr-client/arr-client/issues/569)). Only Bazarr 1.5.0 works inside the request (72 to 448 ms in the round). The five-minute wait is therefore a safe limit for 1.5.0 and for providers that answer slowly; nothing in the round came near it, and on 1.6.2 the queue never reaches it. The real durations with real providers are still not measured.

## Decision

Bazarr 1.6.2 runs the automatic search (`PATCH {movies,episodes}/subtitles`), the manual download (`POST providers/*`) and the synchronization (`PATCH subtitles`) inside the request and answers only when the job is done (its `episodes_subtitles.py`, `providers_episodes.py` and `subtitles.py`). These three writes now wait up to 5 minutes instead of the client's 30 seconds. Deleting keeps the default.

To allow it, the HTTP client honours the `timeout` of a write request too; before, only a read could set one. No other service sets a timeout on a write.

A write that still gets no answer stays an unknown outcome: it is never sent again by the app, and the message says the request may still be running, was not sent again, and that refreshing shows what changed. While waiting, the screen says it can take minutes and that leaving the screen does not cancel the request.

## Why

A search over several providers, or ffsubsync on a long video, can take longer than 30 seconds. Reading that as "no answer, outcome unknown" every time is not true to the user. Five minutes is the client's whole-attempt limit and above the 2 minutes of the manual search.

## What is not known

The real durations were not measured; the dev stack's Bazarr has no providers. The limit is a starting point and `docs/release-checks.md` has the lines to measure it on a real Bazarr.
