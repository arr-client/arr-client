---
date: 2026-12-17
title: "A torrent says which series, movie, album or book it is for, by its hash only (#729)"
---

The Torrents board and a torrent's screen say what a torrent is for, from data the app already reads: the queue of the library services (Sonarr, Radarr, Lidarr, Readarr) and the torrent list of qBittorrent. qBittorrent stays read only (FR-031, decision of 2026-12-11): no request and no write is added to qBittorrent, no request is added per torrent, and no notification is sent.

**The match rule.** A queue entry goes with a torrent when the entry's `downloadId` equals the torrent's hash or its version 1 hash (`infohash_v1` of a hybrid), compared in lower case. Nothing else counts: never the release name, the category, the size or any likeness of text. A torrent no queue entry names by hash shows nothing extra, no "unknown" label and no guess. Several entries can name one torrent (a season pack): they are all listed under "For N items", five at most and then "and N more".

**Where the data comes from.** The qBittorrent module cannot see the library, so the module asks the app through `TorrentLibraryScope` (core), as the detail screens ask for slots. The app answers with `QueueTorrentLibrary` (`apps/arr_client/lib/app/slots/torrent_library_slot.dart`), built from the queue controller's state. While a torrent screen is shown the app watches the queue, which is the read the Activity tab and Home already make: one queue read per added library service, on the queue controller's own 4-second timer (30 seconds after failures), stopped when the screen is left or the app goes to the background. The screens add no timer: the torrent list stays on the existing `VisiblePoller`. With no library service added the app does not watch the queue and the list is unchanged.

**What is shown.** The name, the numbering, the images and the state come from the queue entry as the app already shows them in the queue: the series title and the episode number for an episode, the movie, album or book name as the app words it, the poster or cover through the same thumbnails as the queue (so the third-party artwork setting applies: with it off a generic icon shows and no image is requested), and the state of the entry in its colour, icon and word. Server-supplied titles are shown as the services give them. When more than one library service is added the line names the service. A tap on the line opens the item's own screen through the service's own detail route; a tap on the rest of the row opens the torrent.

**A queue that could not be read.** Only a queue read without a failure and not out of date counts. A torrent in no readable queue is not called unmatched: the chips "In a library queue" and "Not in a queue" (with counts, shown only when every queue was read) are hidden, the footnote says a queue could not be read, and a torrent another queue still names is still matched. A torrent that has left the queue (imported and removed) is unmatched, which the footnote says: only torrents in a queue are matched.

No new colour: the state colours of `docs/design/state-colours.md`, always with words and icons.
