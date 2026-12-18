---
date: 2026-12-17
title: "The movie page shows its download, or why it is stuck, with a link to the queue entry (#768)"
---

The movie page already carried the download progress slot, but the slot showed nothing unless a download client (qBittorrent) was in the profile, and nothing at all when the queue could not be read. It now stands on the queue alone.

**No new read.** The slot watches the queue controller for its instance, the same refcounted read the Activity tab and Home make, on the controller's own 4-second timer, stopped while the page is hidden (`VisibleWatch`) and while the app is in the background. No request is made per movie and no timer is added. The client progress watch is added only when a download client is in the profile and an entry expects it.

**What is shown.** One card for each group of alike entries of the movie (or of its series, for a season pack), through `QueueEntrySummary`: the release title, the state with its icon and word, the first message of the server only when the shown severity is not ok (the existing queue path, two lines), the bar, percent, size left, time left, quality, client and indexer. The border is the state colour: purple for downloading, orange for a warning, red for an error (`QueueEffect.severityOf`). **Open in queue** opens the existing queue entry screen. There is no remove or blocklist here.

**Honest states.** A queue that failed before it was ever read shows its failure with Retry. A queue shown from an earlier read that now fails says how old it is, with Retry, also when no entry is left. While the first read is still under way, and while the page is covered and the queue is not polled, nothing is added or changed on the page, so that the page does not shift under a route change. Only a queue that has no failure says nothing for a movie that has no entry. Artwork is not involved.

The card is shared, so the series, episode, artist, album, author and book pages gain the same card without a download client.

No new colour: the state colours of `docs/design/state-colours.md`, always with words and icons.
