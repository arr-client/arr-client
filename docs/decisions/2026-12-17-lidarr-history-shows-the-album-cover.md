---
date: 2026-12-17
title: "Lidarr history rows show the cover of the album, from the record already read (#778)"
---

Lidarr History rows show the square cover of their album. No request is added: the pictures come from the `album` object that the history page already embeds (`includeAlbum=true`), for the History tab and the history of an album (the history of an artist shows covers only where its records embed an album). Page size and paging are unchanged.

**Where the artwork comes from.** The three Lidarr history reads (all, of an artist, of an album) pass a reader of `album.images` to the shared history read, as Readarr does with `book.images`. The recorded history of Lidarr 2.0.7.3849 and 3.1.6.5079 embeds the album with a `cover` and a `disc` image; the cover is kept as the picture and the disc is read as another type, which a cover never uses. The recorded artist history embeds no album, so it gives no picture; the recorded blocklist embeds the artist only, so the Lidarr blocklist keeps the block icon (a read per row would be a new request). An event with no album, or an album with no images, gives an empty list.

**What a row shows.** Following the rule of #767 for History rows: an album event with a picture shows the square cover as its leading picture, with the event icon (in the state colour) and the event word beside the title; an album event with no images keeps its event icon alone. An album whose images are all non-picture types (for example only a disc image) is not empty, so its row takes the cover branch and shows the placeholder album icon, with the state-colour icon still beside the title. The artist's history keeps its event icons where the server sends no album; the all-history and album-history screens show covers. The cover is decorative, the row reads to TalkBack as before, the row tap target and state colours are unchanged.

**Artwork off.** The cover goes through the same authenticated image loader of the instance as every other cover, so the third-party artwork setting decides: with it off a placeholder shows and the loader is asked for no picture.

**Not done.** The Lidarr blocklist, and Bazarr, Prowlarr and qBittorrent rows.
