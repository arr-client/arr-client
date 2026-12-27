---
date: 2026-12-27
title: "A Seerr person page shows their credits as poster rails with a filter and a quick sheet"
---

The person page of Seerr listed acting and crew credits as one text row each (#908). It now shows them as posters, the way Discover and More like this do, through the shared `PosterRail` and `PosterCard`.

- **Two rails, newest first.** Acting and Behind the camera are each a rail. The sort uses the release date (the year when only the year is known); credits without a date come last, keep the server's order, and say "No release date" under the poster. The line under a poster is the year and the role in one line.
- **State from Seerr only.** A poster wears the state Seerr gives for the title (Available, Partly available, Waiting for approval, Blocklisted and the rest of the request look, an icon and a word, the 4K state when only that is set). A title with no state wears nothing: the app never says In library for a title Seerr did not report as available or partly available. The filter Not in library keeps every credit that is neither available nor partly available (standard or 4K), so a requested title is still "not in library".
- **Filter on the device.** All, Not in library, Movies and Series, each with its count over both rails. The counts cover every credit, not the capped rail. A filter that leaves nothing says so and offers Show all credits. The choice is not kept when the page is left.
- **Capped and lazy.** A rail holds the newest 20 and says "Showing 20 of N"; See all turns that rail into a grid of every credit built lazily, with a 48 dp Show fewer. The other rail is not affected.
- **Quick sheet.** A long press (or the screen reader action Quick look or Quick request) opens a small sheet in the Seerr module: poster, title, year and role, the state or "Not in library", Request when the account may request and the list is not old, and Open page. The sheet from #895 lives in the app package, which the Seerr module cannot import, so this is a second, smaller sheet; it reads the account only when it opens and never writes. Request opens the existing request form.
- **Old data.** After a tap, a long press or a request, the page reads again when the user comes back, so a request shows. If a refresh fails after credits were shown, the credits stay with the usual stale notice and Retry (before this change a failed refresh dropped the posters). While the list is old the sheet does not offer Request.
- **Artwork off.** The posters are typographic tiles with the title in type and the state in words; no picture is asked for. The text list the issue mentions is not built: the tile already carries title, year, role and state.
- **Not done.** No wide-screen grid on the page (the rails stay rails; See all gives the grid); no rating on the poster.
