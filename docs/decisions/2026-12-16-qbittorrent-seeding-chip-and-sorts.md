---
date: 2026-12-16
title: "The qBittorrent board gets a Seeding chip and the sorts time left, ratio and seeds (#675), on the phone only"
---

The Torrents board of qBittorrent adds, read only and without any new request, a Seeding summary chip and three sorts (#675). The decision of 2026-12-11 (`qbittorrent-read-only-screens`) and FR-031 stay as they are.

- Seeding follows qBittorrent's own WebUI filter (`torrentfilter.cpp`, `isUploading`): uploading, forced uploading, stalled uploading ("Seeding, idle"), queued uploading and checking before seeding. The app reads `queuedUP` as "Completed, queued" and `checkingUP` as Checking; both stay so in the row, and count for the chip. Paused or stopped finished torrents are not seeding. The chip overlaps Completed, so the counts of the chips do not add up to the total; the count of the chip equals the length of the list it shows.
- The chip uses the green of completed and seeding, an upload icon and the word Seeding; the spoken label is "Seeding: n".
- Time left puts the soonest first; no estimate (qBittorrent's 8640000 as infinity, or none) is last. Ratio puts the highest first; an unknown ratio (-1) is last. Seeds puts the most first. Equal values are in name order, then hash, so the order is stable.
- The saved view keeps the new sorts and the chip by name; an unknown saved sort reads as name.
