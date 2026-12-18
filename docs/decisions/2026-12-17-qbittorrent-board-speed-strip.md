---
date: 2026-12-17
title: "The qBittorrent Torrents board shows the speeds, limits and connection in a strip, from the read it already makes (#777)"
---

The Torrents board shows a strip above the summary chips: the download speed now with its limit, the upload speed now with its limit, and the connection as a badge. qBittorrent stays read only (FR-031, decision of 2026-12-11): no request, no write and no notification is added.

**Where the data comes from.** `TorrentSnapshot.server` is built from the `server_state` of the `sync/maindata` read the board already makes and polls every 4 seconds (#723). The strip only draws it, so it moves with the list and costs no request. `TorrentSnapshot.serverReported` is true when the server sent a `server_state` at all; `ServerState` alone cannot tell "reported zero and unknown" from "never reported".

**What is shown.** "Down 4.2 MiB/s (limit 10.0 MiB/s)" with a purple arrow and "Up 120.0 KiB/s (no limit)" with a green arrow, the colours of the speed graph on the service page (`ItemStateColors.downloading` and `downloaded`; no new colour). The limits are numbers only: no toggle and no alternative-limit switch. The connection badge always has an icon and a word: Connected (green, link), Firewalled (orange, shield), Disconnected (red, broken link), Connection not reported (grey, question mark). Firewalled and Disconnected add one plain sentence under the badge, for example "qBittorrent has no connection; torrents cannot download or seed."

**Honest states.** The strip is not built while the first read loads or has failed, and not when the server sent no `server_state`: it never shows a zero speed or an Unknown connection as fact. After a failed read the board keeps the last data, and the strip keeps the last numbers in grey, drops the colour of the connection and the meaning sentence (the connection is not known to be current), and says "As read N minutes ago" from the time of the last good read, updated each minute. A connection is never shown green while the read is stale.

**Access.** The strip is one plain element for TalkBack, "Connected. Down 4.2 MiB/s, up 120.0 KiB/s" (with the age when stale); it is not a live region, so the 4-second updates are not announced. It wraps to lines at 320 dp and at 300% text. The list below it is unchanged: the strip is part of the header, the first item of the same lazy list.

**An empty list.** When the server reported a `server_state` but the list has no torrents, the strip is shown above the empty message, with the same honesty rules (grey and "As read N minutes ago" when stale). "No torrents" beside a disconnected client would otherwise read as all fine. With no `server_state` and no torrents only the empty message shows.

**Alternative speed limits.** The limits shown are `dl_rate_limit` and `up_rate_limit`, where 0 or less reads "no limit". The app assumes the server reports the limit in effect and does not read `use_alt_speed_limits`. Every recorded fixture has limits of 0 and the alternative limits off, so what qBittorrent reports with the alternative limits on is not proved by a fixture, and none was invented.
