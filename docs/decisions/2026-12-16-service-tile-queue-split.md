---
date: 2026-12-16
title: "The Home tile of Sonarr, Radarr, Lidarr and Readarr splits its queue into downloading, needs attention and waiting, with the classification of the Activity badge (#724)"
---

The tile counted every queue entry as "N downloading", so five failed entries read "5 downloading". It now uses `QueueTally` (core), which counts the attention part with `QueueAlerts` (and so `QueueEffect`, the rule of the Activity badge, the Home rows and the Warning filter) and splits the rest.

- Downloading: `QueueEffect.downloading` entries that are not queued, paused or delayed. Waiting: queued, paused, delayed, and plain `importPending` entries. Needs attention: `QueueEffect.needsAttention`, red with an error icon when `QueueAlerts` counts an error, otherwise orange with a warning icon. Entries already imported or ignored are in no count.
- Marked as seen (`seenAlertsProvider`): left out of the attention count as the badge leaves them out, and the tile says "N marked as seen". A zero count is left out, so a tile whose queue is empty, or holds nothing that is downloading, no longer says "0 downloading"; no earlier test or document expected that line.
- Colours are `ItemStateColors` (purple, red, orange) and the neutral tone of the status palette, always with words and an icon; no new colour.
- The attention words say where the pill leads ("tap to open the queue"). A tap on the attention pill (48 dp, its own button inside the tile) does not also open the service, which a test checks. It sets the queue filter to Warning and opens Activity on the Queue tab; a screen reader gets the same as an action. The label of the tile lists the counts.
- No new read or write: the queue is the read Home already makes. qBittorrent's tile is unchanged and the allow-list is untouched.
- Not run: a device, TalkBack on a device, a real server.

Limits:

- An entry whose status is failed or downloadClientUnavailable but whose tracked state is importing is still counted as downloading: `QueueEffect.of` does not treat it as stuck, and the Activity badge and the Warning filter agree, so the tile matches them. A change to the classifier is a follow-up, not part of this change.
- The Warning filter is global: `QueueFilter` has no instance field. A tap on a pill shows the warnings of every instance and service, so the queue can show more rows than the number on the tile.
- While the queue of a library service loads, its tile now shows a purple "Downloading: loading" pill with the downloading icon, where it was plain text before.
