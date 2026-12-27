---
date: 2026-12-27
title: "Home ends with a Trending now rail of titles you do not have"
---

Issue #909 gives a busy Home something new to meet. Until now every Home rail came from the library and the calendar, so someone who had seen what the library holds never met a new title on the screen opened most.

- **One rail, last.** When the profile has a discovery source, Home ends its title rails with Trending now, after the library rails and before the services strip. It never sits before Tonight. On a quiet day it sits under the quiet lines.
- **Same read as Discover.** The rail watches the same per-profile Trending rail provider as the Discover tab and Search, so a Home that was just opened does not make Discover read again and the other way round. A pull to refresh on Home reads it again, only when it was already read.
- **Not in the library, not requested.** Titles Seerr marks available, partly available or requested are left out. If every title is held the rail is absent, with no empty heading. The line under the heading says the titles are trending on the service, not a personal pick, using the same words as the Search Trending rail.
- **Quiet failure.** While it loads the shared poster skeleton shows. If the first read fails the rail disappears with no error, no retry and no red; the Discover tab still shows the failure. An older read stays with its Read at time.
- **Posters.** A poster opens the title page of the discovery service and See all opens the Discover tab. With third-party artwork off the posters are the shared typographic tiles and no image is asked for.
- **Not done.** The setting Show Trending on Home is not built: a profile without a request service shows nothing, and the rail is one row at the end. The long press quick sheet came to this rail with #926.
