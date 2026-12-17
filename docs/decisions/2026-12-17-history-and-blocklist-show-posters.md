---
date: 2026-12-17
title: "History and blocklist rows show the poster of the movie or series, from the record already read (#767)"
---

Radarr History rows and the Sonarr and Radarr Blocklist rows show the poster of their movie or series. No request is added: the pictures come from the `movie` or `series` object that the page already embeds, and page size and paging are unchanged.

**Where the artwork comes from.** The shared history and blocklist reads of the Servarr client take an optional reader of a record's images. Radarr reads `movie.images` for both pages (the history already asked for `includeMovie=true`); Sonarr reads `series.images` for the blocklist, with the same reader its history and calendar use, so a series cover is addressed on the instance as `api/v3/mediacover/<series id>/poster.jpg` and its remote address is kept as the second choice. The recorded blocklists of Sonarr 4.0.0.748, 4.0.20.3014 and 5.0.0.3041 and of Radarr 5.6.0.8846 and 7.0.3.10918 embed the object with its images, so no `includeSeries` or `includeMovie` is sent on the blocklist. The recorded Radarr history page carries no `movie`; the recorded `history_imports` pages of both pinned versions do, and the contract tests read the poster from those. A record without images gives an empty list.

**What a row shows.** A Radarr history row with a movie shows the poster as its leading picture, with the event icon (in the state colour) and the event word beside the title as for an episode still; a Sonarr history row keeps the episode still; a series event without an episode keeps its icon, and so does a movie event whose record has no pictures (the History row shows a poster only when the server sent one). A blocklist row of a movie or series shows the poster, or the placeholder when the record has no pictures; its kind is the entry's own (`subjectKind`, else the kind of its item), no longer fixed to a book. A row with no known subject keeps the block icon. In select mode the poster is the checkbox tile's secondary widget, so it sits beside the checkbox and the tile stays at least 48 dp tall.

**Artwork off.** The poster goes through the same authenticated image loader of the instance as every other poster, so the third-party artwork setting decides: with it off a placeholder shows (where a poster is shown) and the loader is asked for no picture. No key or address is placed in a URL the app shows or logs. The poster is decorative: TalkBack reads the row as before.

**Not done.** The movie history on the movie page (unchanged), Bazarr, Prowlarr and qBittorrent rows.
