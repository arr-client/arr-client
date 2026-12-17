---
date: 2026-12-17
title: "A Bazarr candidate shows at most two Also lines, and a long video name keeps its extension (#741)"
---

A candidate listed every release after the first as its own Also line, so one row with about 40 entries grew very tall, the 500-character cap on server text kept the start of a long video file name and dropped its extension, and a path ending in a slash showed the last folder as "Your video".

- Also lines: the first release stays a "Release:" line and at most two further releases show as "Also:" lines (`alsoLinesShown`). When more exist, a button reads "Show N more releases" and lists all of them; once open it reads "Show fewer releases". The button sits outside the merged spoken row, with a 48 dp target, an icon and words. The open state lives in the screen's state only and is not stored.
- Video name: a name over 120 code points (`videoNameLongest`) is cut in the middle by code point, keeping the start and the end, so the extension stays visible and no character is split. A name of 120 or fewer is shown whole.
- Trailing slash: a path ending in a slash or a backslash has no file name, so no "Your video" line shows, as when Bazarr sent no path.
- Writes: none new; reads: none new.
- Not run: a device, TalkBack on a device.
