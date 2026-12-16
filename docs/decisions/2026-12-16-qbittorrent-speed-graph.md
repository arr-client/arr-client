---
date: 2026-12-16
title: "The qBittorrent service page draws a speed graph of the last 10 minutes from the read it already makes, kept in memory only (#676)"
---

- Where the readings come from: the `ClientSummary` the service page already reads (the `server_state` of `sync/maindata`). A reading is taken only when that read answers while the page is open; there is no timer, no background poll, no new request, no write, no notification and no allow-list change.
- Window: at most 10 minutes (by the time of the answer) and at most 600 readings, whichever is smaller. Older readings are dropped as new ones arrive. The window lives in an auto-disposed provider per service instance, so it is empty when the page is opened, is not shared between two qBittorrent services, is cleared when the profile changes or the service is rebuilt, and is never written to the device (no database, no preferences).
- Gaps: a failed read adds one gap marker (never a second one in a row, never at the start). The lines are broken at a gap; a failed read is never drawn as zero. The page says in words that the last read failed while the last entry is a gap. A gap that ages out of the window leaves no gap at its start.
- Fewer than two readings: the page says it is collecting readings and draws no axes.
- Chart: a small `CustomPaint` line chart inside the existing `ChartCard` of the Statistics screens (title, text summary that is the text alternative, and the chart-or-table switch). No charting dependency was added. Download is the existing downloading state colour (purple), upload the existing completed or seeding state colour (green): no new colour. The two lines are told apart by more than colour: download is solid and upload dashed, and the legend names each in words with a down or up arrow icon. The scale (0 to the highest value), the left end ("N minutes ago") and the right end ("Now") of the time axis are text, so they follow the text size.
- Text alternative: "Download speed over the last N minutes, now X, highest Y" and the same for upload, shown as text and read by TalkBack in place of the drawing. The table gives the same numbers.
- Not built: an average, a per-torrent graph, a longer history (qBittorrent keeps none in its Web API), saving the window, a notification for a speed.
