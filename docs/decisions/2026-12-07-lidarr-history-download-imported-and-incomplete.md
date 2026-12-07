---
date: 2026-12-07
title: "The Lidarr history events downloadImported and albumImportIncomplete have words, icons and tones of their own (#428)"
---

Lidarr 2.0.7.3849 and 3.1.6.5079 write `downloadImported` (after the import of a whole download) and
`albumImportIncomplete` (the download had fewer tracks than the album) into the history; both read "Other
event" with the clock icon.

- `HistoryEventType` gains `downloadImported` and `importIncomplete`; the servarr record reader maps the two
  words. Nothing is sent to the server and no request changes.
- `downloadImported` is its own row, "Download imported", not folded into `imported`: a manual import writes
  `trackFileImported` and then `downloadImported`, and folding would count one import twice in the statistics
  and the import notifications, which both count `imported`. It uses the import icon and the downloaded tone
  of `ItemStateColors`.
- `importIncomplete` reads "Import incomplete", with a warning icon and the needs-attention tone, because the
  person can act on it (import by hand). The raw record stays in the detail sheet.
- Neither is added to the filter kinds of the history screen, which stay the six the services share.
- Sonarr, Radarr and Readarr never write these words; their event labels show them as "Other event".
