# The Lidarr page

Open a Lidarr service from the services strip at the bottom of Home. The page starts with covers and ends with the figures. Artists, albums, the library, Wanted and the other screens of music are in [Music and books](Music-and-books).

- **New for you**: a row of square album covers, the albums that arrived in the last 7 days, newest first, at most the 10 or so the recent-imports read returns (Lidarr's read stops at 10 albums or at the first page that holds an older event, so an album imported 8 days ago or more is not here). Under each cover are the artist and album, and the day it arrived ("Today", "Mon"). A small chip in the corner of the cover has an icon and, from 104 dp wide, the word Downloaded. A cover is 104 dp wide on a phone and 128 dp from 600 dp. Tap a cover for the album. **See all** opens the library.
- **Coming soon**: the same row for the albums that come out in the next 14 days, soonest first, at most 20. Each cover says the day, and its chip says the state in an icon and a word: Unreleased, Missing or Downloaded. Tap a cover for the album. **See all** opens the calendar.
- **Downloading now**: what is in the queue of this Lidarr and is under way, with a bar and the percentage. It is on the page only while something is downloading. A download that needs a look is not in this list.
- **Missing**: the red shelf of monitored albums that are out and not all on disk, with a **Search** button under each, and **See all missing** for the Wanted list.
- **This week** and **Your music**: the week in numbers and the counts of artists, albums, tracks on disk and missing tracks, then the shortcuts: Library, Calendar, History, Search and add, Statistics, Status and the rest.

A row with nothing in it is not on the page, and no line says that nothing is there.

## Discover music

**Discover music**, one of the shortcuts on the page, offers music from the library you already have. Nothing outside your Lidarr is asked, so it works without Seerr.

- **Search for an artist to add** at the top opens the search that adds an artist.
- **Coming soon** and **New for you** are the two rows above, with the same windows.
- **By genre**: chips made from the genres your artists already have in Lidarr, the 24 most common (the page says so when there are more). An artist with no genre is in none. A chip opens the artists of that genre, each with its state as an icon and a word (Downloaded, Missing and the rest).
- **More from artists you follow**: albums you do not monitor yet, of artists you monitor, newest first, the newest 20 (the page says "Showing the newest 20 of N" when there are more). Under each cover, **Monitor** starts monitoring the album in one tap and the cover leaves the row; if it fails, the reason is said and the cover stays. The day under a cover is the release day Lidarr holds.
- A saved list of artists, read before and not readable now, is shown with "Read at" and a Retry button; with none saved, the genres say they could not be read and offer Retry. A row with nothing in it is not shown.

It suggests nothing from outside your library: "not heard from in a while" is not offered because no server tells it.

## When the data is old, being read or could not be read

- **Old**: if a read failed after an earlier one worked, the row stays and a dim dot with "Read at 20:04" (or the day and time) sits under its heading, with a **Retry** button. There is no red strip.
- **Being read for the first time**: a progress bar under the heading, read aloud as "Loading from" and the name of the service, and no covers yet.
- **Could not be read, nothing read before**: the heading, the reason in words and **Retry**, and no covers.
- **Cut short**: when the read of recent albums stopped at its page limit, the page says "Showing the latest N albums. Older albums are not shown."

## Pictures

With third-party artwork off in Settings, or for an album that has no cover, each card is a tile with the title in type, and the app asks for no picture.

## Where Needs attention went

The page no longer has a Needs attention block. A download that is stuck or failed, and the errors the server reports, are in **Service health** in Settings, and a stuck download opens the Warning filter of Activity from there.
