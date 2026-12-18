---
date: 2026-12-18
title: "Home download rows show the client's figures, with a totals line on Home and the Activity queue (#728)"
---

The Active downloads section on Home now reads the qBittorrent progress the Activity queue already reads (`clientProgressProvider`, one poll, no new request type, polled only while a screen that shows it is visible) and builds each row's client lines with the same function as the queue and the movie page (`clientLinesFor`). No write is added; the qBittorrent allow-list is untouched (decision of 2026-12-11, FR-031).

**The totals line** (`DownloadTotals`) heads the Home section and the Activity queue. It counts over every entry of every service, not only the five rows Home shows, and not over the Activity filter.

- Downloading is the queue effect `downloading`, counted per entry. Needs attention is the queue effect `needsAttention` (stuck or failed), counted apart, red with the error icon when one entry has failed, otherwise orange with the warning icon, as in the Activity alerts bar. A failed or stuck entry is never added to downloading, and its torrent adds nothing to the speed or the time.
- Speed is the sum of the matched torrents of the entries that are downloading, each torrent once (by client and hash), so a season pack of ten entries adds its speed once. Time is the shortest known time left among them, "first done in about M min", or "first done in under 1 min". A part that cannot be known (no client, a client that cannot be read, no torrent matched, no time given) is left out, never zero. Torrents that match only some of the entries make the speed a sum of what is known; the line does not claim more.
- The count is announced as a live region when it changes; the speed and time are not, so a changing speed never speaks.
- Entries of a stale or failed service are still counted from what was last read, and the existing stale notice sits directly under the line.

**A client that cannot be read.** Rows keep the server's figures and, when a shown row expects a torrent, the existing notice says the live progress is unavailable, with Retry.

No new colour: `docs/design/state-colours.md`. The line is one chip per state with an icon and words, in a wrapping row so it wraps at 300% text.
