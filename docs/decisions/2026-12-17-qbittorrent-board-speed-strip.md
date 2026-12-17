---
date: 2026-12-17
title: "The qBittorrent Torrents board shows the speeds, limits and connection in a strip, from the read it already makes (#777)"
---

The Torrents board shows a strip above the summary chips: the download speed now with its limit, the upload speed now with its limit, and the connection as a badge. qBittorrent stays read only (FR-031, decision of 2026-12-11): no request, no write and no notification is added.

**Where the data comes from.** `TorrentSnapshot.server` is built from the `server_state` of the `sync/maindata` read the board already makes and polls every 4 seconds (#723). The strip only draws it, so it moves with the list and costs no request. `TorrentSnapshot.serverReported` is true when the server sent a `server_state` at all; `ServerState` alone cannot tell "reported zero and unknown" from "never reported".

**What is shown.** "Down 4.2 MiB/s (limit 10.0 MiB/s)" with a purple arrow and "Up 120.0 KiB/s (no limit)" with a green arrow, the colours of the speed graph on the service page (`ItemStateColors.downloading` and `downloaded`; no new colour). The limits are numbers only: no toggle and no alternative-limit switch. The connection badge always has an icon and a word: Connected (green, link), Firewalled (orange, shield), Disconnected (red, broken link), Connection not reported (grey, question mark). Firewalled and Disconnected add one plain sentence under the badge, for example "qBittorrent has no connection; torrents cannot download or seed."

**Honest states.** The strip is not built while the first read loads or has failed, and not when the server sent no `server_state`: it never shows a zero speed or an Unknown connection as fact. After a failed read the board keeps the last data, and the strip keeps the last numbers in grey, drops the colour of the connection and the meaning sentence (the connection is not known to be current), and says "As read N minutes ago" from the time of the last good read, updated each minute. A connection is never shown green while the read is stale.

**Access.** The strip is one plain element for TalkBack, "Connected. Down 4.2 MiB/s, up 120.0 KiB/s" (with the age when stale); it is not a live region, so the 4-second updates are not announced. It wraps to lines at 320 dp and at 300% text. The list below it is unchanged: the strip is part of the header, the first item of the same lazy list.

**Limits of this.** An empty list shows only the empty message (the existing behaviour), so a disconnected client with no torrents shows no strip; the question the strip answers is why torrents are stalled.
