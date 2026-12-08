---
date: 2026-12-08
title: "A Lidarr artist that lists no image is asked for its poster at the MediaCover path (#460)"
---

A stored artist whose `images` is an empty list gets one poster, `api/v1/mediacover/artist/<id>/poster.jpg`, loaded as every other instance cover is: with the credentials in the headers, under the artwork size limit, and covered by the existing allow-list entry. When the server has no such file the placeholder stays. Nothing is asked besides the picture itself.

A throwaway Lidarr 2.0.7.3849 (`lscr.io/linuxserver/lidarr:2.0.7.3849-ls153`) with two added artists answered both with `images: []` while holding `poster.jpg` for each. The path answered 200 `image/jpeg` with the API key, 401 without it and 404 for an id it does not have.

The empty list decides, not the version: the releases that stop leaving the list empty are not known, and an artist of a newer server with no picture at all only adds one request that is answered with 404. A list that has entries is read as before, even when none of them is usable. Only the poster is asked for, so the artist page of such an artist has no fanart or banner.

The address has no `lastWrite`, so a poster the server replaces is shown again only when the artwork cache reloads it.
