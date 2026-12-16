---
date: 2026-12-16
title: "Home Overview request and download rows show the poster and the state colour (#679)"
---

Owner direction: graphic, colourful rows; downloading purple, missing red, downloaded green, warning orange, always with words and icons.

- **Downloads.** An active-download row on Home uses `queueLeading`, the widget the Queue tab now also uses: `EpisodeThumbnail`, `CoverThumbnail` or `PosterThumbnail` by kind, with the state badge. Home always draws the thumbnail, so an entry whose record carries no image shows the placeholder (initials of the release name) where the Queue tab draws none.
- **Requests.** A request row draws `PosterThumbnail` of `DiscoveryTitle.poster`, the poster already read for the title name (`homeRequestTitleProvider`), with the Discover rules: initials for a series, the movie icon for a movie, never an error. The row text names the title; the picture is outside the spoken label.
- **Standing.** `_standing` text is replaced by a `StateChip` from `requestStanding`, which follows the Requests tab's `requestLook`: waiting orange, approved purple (with "Approved, being fetched" when the server lists a download), available and completed green, partly available amber, declined and failed red, removed, blocklisted and unknown grey, each with its icon and word. The chip shows on both Home sections. The words come from the app's ARB (`homeRequest*`; `homeRequestProcessing` gone, `homeRequestFetching`, `homeRequestBlocklisted`, `homeRequestUnknown` added) because feature code does not import a module. "Approved · Processing" is now "Approved" or "Approved, being fetched", as on the Requests tab.
- **No new read.** The poster and the queue image come from records already read. Third-party artwork off: the instance loader hands out no image, so the placeholder shows and nothing is requested. Rows stay capped (`homeRowLimit`) and built lazily.
- **Tests.** `home_download_covers_test.dart` and the new group in `home_requests_test.dart`: the right cover or poster on the right row, each standing's colour, icon and word, artwork on and off against a spy over the instance loader (`ArtworkSpy`), 320 dp at 200% and 300% text in light, dark and true black, spoken labels. Mutations that failed the tests: another row's poster (requests and downloads), a standing recoloured, an image fetched around the setting.
- **Not run.** No phone, emulator or TalkBack; no real Seerr or Sonarr server.
