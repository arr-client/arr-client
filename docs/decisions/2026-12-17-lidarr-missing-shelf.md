---
date: 2026-12-17
title: "The Music page has a red Missing shelf of albums with a Search button (#753); it is the block of the Sonarr shelf, fed by the Wanted read"
---

The Music page listed no missing album; the only trace was the count on the Home tile and a link to Wanted. It now has a Missing block after Downloading now.

- One block: `MissingBlock` and `missingShelfProvider` (#713) are shared, not copied. `missingShelf` in `dashboard_logic.dart` takes episodes and albums; the card draws an episode as before and an album with `CoverThumbnail` (square), "Artist - Album" (`wantedItemName`, the name the Wanted row and its search button already use), the release year and "N of M tracks on disk".
- Read: no new request. The provider reads page 1 of the Wanted list through `LidarrWantedAdapter.missingBy` with the default order (release date, newest first, monitored only), as Home and Wanted do; the adapter asks for 50 and the block keeps the first 8 that qualify. Behind that read the adapter also reads the queue, as it does for every Wanted read; nothing was added to it. The header "N missing" is the `totalRecords` of that response (`ResultPage.total`, passed since #718).
- Released: the block does not decide it. An album is on the shelf when it is monitored and its state is Missing or Partly downloaded; the state is the `albumState` of the Wanted row, which applies the calendar-day rule of the album row (`releaseComesLater` once #759 lands, a private function until then). An unreleased album reads Unreleased and an album in the queue reads Downloading or Needs attention, so both are left out. No second copy of the rule exists. An album that has some tracks reads Partly downloaded whatever its date, as its row does, so it is kept.
- Search: the button calls `searchWanted` with the one album, as a Wanted row does; for one item Wanted asks no confirmation, so neither does the shelf. The command, message and failure wording are Wanted's, and the write allow-list is unchanged. While a search of the instance is under way the button reads Searching and is disabled. The spoken name is "Search for Artist - Album", the existing wording.
- Artwork: the cover honours the third-party artwork setting; with it off the placeholder shows and no image is asked for (tested with the loader spy). The cover is 1:1.
- Lazy: the rail holds at most 8 cards however many the server sends (tested with 40, built cards counted with `skipOffstage: false`).
- States: a loading read shows nothing and never says nothing is missing; a failed read shows the error with Retry; with nothing qualifying the block is not on the page, as on the Sonarr page. The refresh of the page reads the shelf again.
- Recordings: the new contract tests check the total and the page size of the recorded Wanted read on Lidarr 3.1.6.5079 (`wanted_test.dart`) and 2.0.7.3849 (`versions_test.dart`). Nothing new was recorded and no server was started.
- Not run: a device, TalkBack on a device, a real server.
