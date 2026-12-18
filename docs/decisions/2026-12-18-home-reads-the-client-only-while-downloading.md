---
date: 2026-12-18
title: "Home reads qBittorrent only while something is downloading, and never shows a speed of zero (#801)"
---

The Active downloads section on Home watched the client progress whenever Home was shown, so qBittorrent's `sync/maindata` was read every few seconds even with an empty queue. The watch now runs only while at least one queue entry of the section is downloading, by the rule `QueueEffect.of(item) == QueueEffect.downloading` that the totals line already uses, and is released when none is. It is still released while Home is covered or the app is in the background. No request is added and qBittorrent stays read-only; the queue is still read as before, so the watch starts again on the next queue read that shows a download.

The totals line leaves the speed out when the added-up speed of the matched torrents is 0, as it does when no client is in the profile or the client cannot be read. A zero is never shown as a figure. The time left of the first torrent is still shown when the client gives it.
