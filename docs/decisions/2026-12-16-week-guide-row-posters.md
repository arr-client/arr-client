---
date: 2026-12-16
title: "The week guide row header carries the poster of its row (#680)"
---

This reverses the part of `2026-12-07-radarr-wanted-release-dates-and-calendar-posters.md` that kept the week guide header text only. The owner's direction is a guide with artwork, so each row header of the week guide shows the poster of its show, movie, artist or book: the images of the first event of the row that has a poster or cover picture, already read in `CalendarEvent.images`. No new read or write.

The poster is 32 dp wide and 48 dp high (2:3) and sits above the title inside the header, not beside it. The header width is unchanged (the larger of 104 dp and 104 dp times the text scale, at most 40% of the width), so the title keeps its whole width at 320 dp and at 200% and 300% text, and the seven day columns keep theirs; the row grows in height instead, which the guide already does when a title wraps. The horizontal scrolling and the sticky header are unchanged. A hidden sizing copy of the header reserves the space without building a second image.

The poster is decoration and is excluded from the spoken tree; the name stays text and the spoken labels of the cells are unchanged. A daily show keeps its header as the expand control with a minimum height of 48 dp, and the poster is inside that control. The poster is `PosterThumbnail`, the widget of the agenda lists (around `ArtworkPoster`), always built with the series kind so the placeholder is the initials of the title, whatever the media, with the instance's artwork loader: it follows the third-party artwork setting, the size and decode limits (decoded at the poster width in device pixels, rounded up to 64) and the sized-failure fallback, so a picture that fails is passed over. A row with no picture, or with artwork off, shows the initials of the title on the existing placeholder, for every kind of media.

Rows of more than 12 titles are in a lazy list, so only the rows on screen build their poster and decode it; up to 12 rows build at once, each at a few kilobytes of decoded pixels. Cell colours, words and icons are unchanged. The month grid shows day markers and stays without artwork: its days list their releases with covers below the grid.
