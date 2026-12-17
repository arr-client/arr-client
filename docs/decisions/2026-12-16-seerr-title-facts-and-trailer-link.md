---
date: 2026-12-16
title: Seerr title page shows the facts of a title, and opens a trailer only on YouTube after asking
---

The title page reads the tagline, overview, genres, running time (`runtime`, or the first `episodeRunTime`), `status`, the release or first air date, `backdropPath` and `relatedVideos` from the `movie/{id}` or `tv/{id}` answer it already reads. No request is added and the write allow-list is unchanged. A field that is missing, null, blank or of the wrong type is left out with its line.

The backdrop is a `MediaImage` built as the poster is (the server's image proxy where the server caches images, TMDB otherwise, only for a plain path) and is shown through the artwork loader: when the loader gives no picture (third-party artwork off) or the answer has no backdrop, the page shows no banner, asks for nothing and keeps the old layout. The banner is decorative for a screen reader.

The release line is neutral (no new state colour) and is always words with an icon. The synopsis is kept whole (control characters replaced, line breaks kept) and folds to four lines only where it is longer than that at the current width and text size; the Show more button is 48 dp.

Trailer link rule: a video is offered only when its `site` is YouTube, its `type` is Trailer or Teaser and its `key` is a plain video id (letters, digits, `_`, `-`, 6 to 20 characters). The app builds `https://www.youtube.com/watch?v=<key>` itself and never opens the `url` the server sends, so a server cannot point the button at another site. At most one trailer and one teaser are shown. Pressing the button asks first (the question names YouTube and says the video opens outside the app); only Open launches the address, in an external application, and a failure says so in a snack bar. Nothing is played inside the app and nothing is sent to the Seerr server.
