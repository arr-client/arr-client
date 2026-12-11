---
date: 2026-12-11
title: "qBittorrent gets read-only screens: browsing is in, every write stays out (FR-031 stays)"
---

Owner decision of 2026-12-11, from the audit in `docs/product/qbittorrent-parity.md`.

- FR-031 ("The app MUST NOT change anything in a download client") is not lifted. The app makes no write to qBittorrent: no pause, resume, remove, add (link or file), limit, category, tag, file priority, tracker change, recheck, queue change, share limit, or preference. The allow-list stays reads and the login.
- The spec's "Out of Scope for 1.0" bullet "Managing downloads in a download client (add, pause, delete, limits, browsing its list), and opening magnet, torrent or NZB files" is amended: browsing the list is now in scope, read only. Managing downloads and opening magnet, torrent or NZB files stay out.
- In scope, read only: the torrent list, a torrent's details, files and trackers (redacted), the service page and Home tile with speeds, counts and health, system pages, a notification for a finished or errored torrent if the owner wants it, and the real-server round for these. The differences between qBittorrent 4.4 and 5.x (`pausedDL` and `stoppedDL` states, `sync/maindata` with `rid`) are carried by the reads.
- Stories that depend on this record: #575, #576, #577, #578, #587, #588. Stories closed by it: #572, #573, #574, #579 to #586, #589.
