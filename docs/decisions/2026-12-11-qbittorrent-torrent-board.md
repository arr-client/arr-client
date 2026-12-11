---
date: 2026-12-11
title: "The qBittorrent torrent board (#576) reads sync/maindata with a kept rid, filters on the phone and shares its read with the queue"
---

The Torrents screen of qBittorrent (#576) is read only, as the decision of 2026-12-11 (`qbittorrent-read-only-screens`) requires.

- The only list read is `GET sync/maindata?rid=N`. `torrents/info` is no longer allow-listed or used. The first read has `rid=0`; every later read sends the `rid` of the last answer and merges the changed fields of each torrent, drops `torrents_removed`, and replaces the whole list when the answer says `full_update`. A `rid` that did not go forward without `full_update`, an answer that cannot be read and a failed request each make the next read start from `rid=0`. All work on the list is proportional to what changed (a hash map), except the sort, the summary and the filters, which are one pass or one sort of the list each time it changes.
- The queue rows of Sonarr, Radarr, Lidarr and Readarr read through the same feed (`TorrentFeed`, one per service instance, reads that overlap share one request), so a poll is one request, not two.
- The board filters and sorts on the phone from the `state` (4.4 `pausedDL` and `pausedUP`, 5.x `stoppedDL` and `stoppedUP`; both read as Paused or stopped, and Completed). The server's own filter names are not used.
- A torrent's name, size, progress, speeds, time left, ratio, seeds and peers, category, tags, added day, state and `error` text are kept. The tracker, `magnet_uri`, `save_path`, `content_path` and every other field are dropped when the answer is read, so no screen can show them. The `error` text is cut to 160 characters and redacted of addresses, paths and tokens.
- A state the app does not know is shown by the name qBittorrent sent ("Unknown state: x"), in the neutral colour. Colours are the existing ones: downloading and metadata purple; completed, seeding green; error and missing files red; stalled, queued, paused and stopped orange; checking, allocating, moving and unknown grey; each with its icon and its word.
- The sort and the filters are kept in the instance's cache document `qbittorrent.torrents.view`; the name box is not.
- Limit: the first answer of `sync/maindata` is read as one answer under the shared client's 64 MiB limit (decision 2026-12-06), which is about 40000 torrents with every field; above that the read fails as unreadable. The list is not paged on the phone: it is a lazy list over the merged torrents, tested at 100000 torrents.
- The screen is reached from a Torrents button on the qBittorrent service page (`TorrentBoardEntry`, a core interface on the download progress capability).
