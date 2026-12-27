---
date: 2026-12-26
title: "A series or movie page ends with a More like this rail when the profile has Seerr"
---

A Sonarr series page and a Radarr movie page end in facts, files, cast and history. With Seerr in the profile they now end in a More like this poster rail (#894), a new detail slot (`DetailSlotName.moreLikeThis`) drawn by the app, the way Requested in Seerr is.

- **Similar, not recommended.** The rail reads Seerr's `similar` list of the title (added to `DiscoveryProvider` as `similar`), not `recommendations`. The heading says what the list is and its line says "Titles Seerr lists as similar"; it never says "for you" or "recommended", because the list is the same for everyone.
- **Last on the page, read late.** The slot is the last child of the page list, so it is built, and Seerr is asked, only when the end is near (on the Sonarr page a `SliverLayoutBuilder` builds it only while the cache extent reaches it, because a `SliverToBoxAdapter` is laid out at once). One read of the first page, twenty titles at most, the title itself left out.
- **Privacy.** Only the TMDB id of the title is sent, to the Seerr of the profile (the first with discovery). The line under the heading says so, in the words of the Discover text without Seerr.
- **Chips.** A title held in the library of the page's own service wears that library's state (icon and word) and opens the library page; a title Seerr says is requested wears Requested; the others wear nothing. Seerr's own Available is not shown: a title that is available but not held by this service gives no chip.
- **Without Seerr nothing.** No rail, no message, no read. A title without a TMDB id reads nothing.
- **Honest failure.** While reading, the shelf shows the loading skeleton. A failed first read leaves one Try again button of 48 dp and nothing else: no error text, no stale mark on the page. A failed refresh of a rail already shown keeps the posters and says when they were read, with Try again below.
- **Library unread.** If the library of the page cannot be read the rail still shows, without library chips, and every tap opens the Seerr title page.
