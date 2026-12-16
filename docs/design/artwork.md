# Artwork

Where each picture comes from, and what is shown when it is missing. The
loading, caching and security rules are those of `packages/core/lib/src/artwork`
and have not changed: an instance's own path (`MediaImage.instancePath`) goes
through that instance's authenticated client; an address of a public host
(`MediaImage.remoteUrl`) is fetched without credentials, only while the user
allows third-party artwork, and never for an address that is private. Files are
kept per instance under a size limit, and every picture is decoded at about the
size it is shown (`ResizeImage`, in steps of 64 px), by rows that the list has
built. A picture that fails is passed over, never reported as an error.

## Sources (Sonarr)

| Shown                 | Record                                                       | Address                                      |
| --------------------- | ------------------------------------------------------------ | -------------------------------------------- |
| Series poster, banner, fanart, clearlogo | `GET series` `images[]`                   | `url` is `/MediaCover/{id}/{type}.{ext}`, read as `api/v3/mediacover/{id}/{type}.{ext}` |
| The same, embedded    | `series` in calendar, queue, history, wanted, manual import  | only `remoteUrl`: the instance path is built from the series id, the type and the extension of `remoteUrl` |
| Episode screenshot    | `GET episode?seriesId=..&includeImages=true`, `GET wanted/*?includeImages=true`, `GET calendar?includeEpisodeImages=true` | `coverType: screenshot`, only `remoteUrl` (a public host) |

Read on real servers (4.0.0.748 and 5.0.0.3041, real series from the metadata
source): `GET episode?seriesId=..&includeImages=true` gives every episode a
`screenshot` with only `remoteUrl` (`artworks.thetvdb.com/banners/episodes/...`;
`url` absent), and none without `includeImages`. `GET calendar` gives them with
`includeEpisodeImages=true` and `GET wanted/missing` with `includeImages=true`
(a special may have none). A series embedded in those records has `remoteUrl`
only, no `url`; `/api/v3/mediacover/{id}/poster.jpg` answers for it. A clearlogo
(`clearlogo.png`) is served on both when the metadata has one (Pioneer One has
none). Both versions keep sized files beside each cover: `poster-250.jpg` and
`poster-500.jpg` (26-33 KB and 85-92 KB, against 452 KB for `poster.jpg` of
Breaking Bad), `banner-35/-70/-500`, `fanart-180/-360/-1280`, none for the
logo. A file of a size that is not kept for a poster is answered with the full
one; a series the server does not have gets 404.

Lists and grids ask for `poster-250.jpg` (up to 320 px wide) or
`poster-500.jpg` (up to 640 px) first, and for the full `poster.jpg` where that
answers 404 or is no picture; a series page asks for the full file.

Sonarr 4.0.0.748, 4.0.20.3014 and 5.0.0.3041 answer the same in the recordings: an episode's
screenshot has no `url`, so it is never on the instance and needs the
third-party artwork setting. Queue and history records embed the episode
without `images`; they show the series' artwork.

## What a row shows

An episode row (season list, wanted, calendar, downloaded, queue, history,
manual import) uses `ArtworkThumbnail` (16:9), the first that loads of:

1. the episode screenshot,
2. the series' clearlogo (on a plain surface),
3. the series' poster,
4. a placeholder: the initials of the series on a colour that its title picks.

Series rows show the poster (`ArtworkPoster`); the series page has a fanart or
banner header with the poster beside the title. Movies, albums and books keep
their poster or cover. No placeholder is an icon of a screen.

Home's Overview uses the same thumbnails: an active download draws the queue row's cover
(`queueLeading`: episode, movie, album, book) with its state badge, and a request row draws the poster of its
title (`DiscoveryTitle.poster`, read for the row already) as `PosterThumbnail`, with the initials of a series or
the movie icon as the placeholder. Both take the instance's loader, so third-party artwork off gives the
placeholder and no request.

## Accessibility

Thumbnails and placeholders are decoration (`ExcludeSemantics`): the row's text
names the episode. Their size does not follow the text size, so rows grow by
their text only.
