---
date: 2026-12-15
title: "Sonarr's header search from every page, and its short and long date patterns and server time zone display, are out of scope"
---

The owner decided on 2026-12-15 on the two rows of the Sonarr parity audit that were left Partial and needed a decision.

- **Header search from every page.** The library's own search is enough. It already finds a title, an alternate title, a TVDB, TMDB or IMDb id and the year. The Search screen stays for adding. The row of `docs/product/sonarr-parity.md` is Out of scope.
- **Date patterns and the server time zone display.** The short and long date patterns and the time zone display of Sonarr's UI settings are dropped. The app keeps the phone's own date format; relative dates, 12 or 24 hour time and the first day of the week (#331, #343) stay as built. The row "UI (first day of week, date formats, ...)" is Out of scope.
- **Calendar options.** Full colour is met: every calendar entry is filled with its state colour. The week header is a date pattern and depends on the decision above, so it is not built; the row stays Partial in the audit for that reason only.
- **No code changes.** This is a documentation decision. The summary counts of the parity document are recounted (Done 80, Partial 1, Missing 1, Out of scope 12, total 94).
