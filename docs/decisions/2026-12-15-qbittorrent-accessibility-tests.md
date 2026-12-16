---
date: 2026-12-15
title: "qBittorrent accessibility tests: service page, Home tile and list too large message at 100, 200 and 300% text in three themes"
---

Issue #662. Tests only; qBittorrent stays read only and has no notifications.

- The service page and the Home tile are each checked at 320 dp wide, at 100, 200 and 300% text, in the light, dark and true black themes, in three states: a firewalled connection with low disk space and every counter, a disconnected client with nothing in it, and (page only) a failed read with its retry. Each test scrolls the whole page and runs the shared guideline checks (tap target size, labelled tap targets, text contrast, colour never alone), through `expectAccessibleThroughout` with one theme per test so a failure names the theme.
- The "This list is too large to read" message of the Torrents board (#645) is checked at 320 dp, 100, 200 and 300% text in the three themes for tap target, label and contrast guidelines.
- The Torrents board, the torrent screen (details, files, trackers), the status page and the events page were already checked at 320 dp, 200 and 300% text in three themes; they are unchanged.
- Not done: TalkBack on a device. It stays on the device checklist (qBittorrent real-server round), so the parity row stays Partial.
