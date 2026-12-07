---
date: 2026-12-06
title: "The This week block of the Sonarr and Radarr service pages counts unmonitored items too"
---

The This week block of the Sonarr and Radarr service pages counts unmonitored items too. `weekEventsProvider` read `calendar` without `unmonitored=true`, and Sonarr and Radarr then leave out every unmonitored episode or movie, including those that have a file (series added or imported with monitoring set to none or future, or episodes unmonitored by hand, still aired and still got downloaded). A library with many of those showed one aired and one downloaded while Statistics, which counts files and history, showed the real numbers. The week bar had an unmonitored segment that could never be non-zero. The request now sends `unmonitored: true`; a downloaded episode with a file is Downloaded whatever its monitored flag (`CalendarStatus.resolve` checks `hasFile` first), an unmonitored one without a file is the grey Unmonitored segment, and bar colours and tokens are unchanged. The calendar screen keeps its own per-profile Show unmonitored option.
