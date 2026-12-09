---
date: 2026-12-09
title: "Readarr author and book pages, series (#482)"
---

## Decision

The author page shows status, rating, genres, next and last book, links and a wide picture, and lists its books by release date or by series. The book page shows its facts, series and links, and each file its cutoff, date added and audio facts. Deleting an author names the folder, file count and size.

## Checked on throwaway servers

Readarr 0.4.18.2805 and Bookshelf 0.4.21.182 were started with tool/devstack and removed afterwards. Their metadata source was set to `https://api.bookinfo.pro`, because the default one did not answer. The answers were recorded and sanitised into `packages/modules/readarr/test/fixtures` (`page_*.json`). Nothing was tried on a device.

- `GET series?authorId=` returns each series with its `links` (book id, `position` text, `seriesPosition` number). The app orders series by title and books by `seriesPosition`, then by the numeric part of `position`. `position` is now an allowed number shape in the fixture sanitiser.
- The server's `lastBook` is unreliable (an upstream query problem), so the next and last book are worked out from the book list.
- A book has no overview of its own; the monitored edition has one, which the app falls back to. Genre lists can hold the placeholder "none", which is dropped.
- A file's `qualityCutoffNotMet` was true after the quality profile was changed, and false for a file of the new cutoff; `dateAdded` and the audio `mediaInfo` strings are shown as sent.

## Choices

- Series are read once per author page and only for By series, so no request is made per row. A failure keeps the date list and offers a retry.
- The links, monitor switch and web links widgets were moved from Lidarr into `packages/ui` and are used by both.
- The delete dialog says the files are deleted in the folder; it does not claim the folder is removed.
