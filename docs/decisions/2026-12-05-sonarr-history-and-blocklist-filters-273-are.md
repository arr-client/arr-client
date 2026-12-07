---
date: 2026-12-05
title: "Sonarr history and blocklist filters (#273) are asked of the server, so paging stays honest"
---

Sonarr history and blocklist filters (#273) are asked of the server, so paging stays honest: one event kind at a time (Imported is Sonarr's `downloadFolderImported`, number 3; `seriesFolderImported` shows only under All), series, quality and language ids as repeated parameters, one protocol for the blocklist (both chosen means none sent). The blocklist also keeps only what matches on the client, in case an older server ignores a parameter. A filter change drops the loaded pages and reads page 1 again. A series chosen on one Sonarr is not sent to another; other services are hidden while a filter is in use. Filters are kept for the session, not saved
