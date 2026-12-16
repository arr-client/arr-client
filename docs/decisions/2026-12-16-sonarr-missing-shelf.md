---
date: 2026-12-16
title: "The Sonarr page has a red Missing shelf of aired episodes with a Search button (#713); it reuses the Wanted read and the Wanted search"
---

The Sonarr page listed nothing that is missing; the only trace was a button to Wanted and the count on the Home tile. It now has a Missing block after Downloading now.

- Read: no new read shape and no new write. The block reads the Wanted list as Wanted does (`WantedProvider.missing`, through `missingBy` with the default order, air date newest first, monitored only, when the service offers `WantedControls`), page 1, in a provider of its own (`missingShelfProvider(instanceId)`) so a slow or failed read never holds up the page. It is read when the block first shows and again by the pull-down of the page, not polled. The Sonarr adapter asks for pages of 50, so the block keeps the first 8 that qualify: monitored, aired, in the Missing state (an episode in the queue is Downloading and is left out), with an air date.
- Total: the header "N missing" is the `totalRecords` of that same response. `ServarrWanted` now passes it to `ResultPage.total` (it was read for `hasMore` only); no request changed.
- Home tile: the tile counter (#678) reads one row through `LibraryCommands.missingCount()`; the shelf reads a page through `WantedProvider`. They are different capabilities with different results and are not shared, so a page that shows both makes two reads of `wanted/missing` per refresh. Not merged, to keep the tile read cheap and independent.
- Search: the button calls `searchWanted` with the one episode, exactly as a Wanted row does. For one item Wanted asks no confirmation (it asks only for several or for all), so neither does the shelf; the message and failure wording are Wanted's. While a search of the instance is under way (`wantedSearchesProvider`) the button reads Searching and is disabled. A search already queued on the server is not read back (the Wanted rows do not show one either).
- Artwork: the card uses `EpisodeThumbnail`, so the third-party artwork setting is honoured; with it off the placeholder shows and no image is asked for (tested with the loader spy).
- State: the Missing colour, the missing icon and the word on every card; no colour added. The Search button sits under the card, not in it, because a card is one spoken button and its contents are not reachable by TalkBack.
- Empty: the block is not on the page while nothing qualifies, as the story asks; a failed read shows the error and Retry of its neighbours, never an empty shelf.
- Recordings: the Wanted read is `overview_wanted_missing` in the fixture of Sonarr 4.0.20.3014 (the only version with that recording); the new contract test checks the total of that page. Nothing new was recorded and no server was started. Writes: none; the allow-list is unchanged.
- Not run: a device, TalkBack on a device, a real server, the same contract test on Sonarr 4.0.0.748 and 5.0.0.3041 (no recording of the wanted read exists for them).
