---
date: 2026-12-07
title: "A wanted movie shows one release date with its kind, and calendar movies show their poster; the week guide header stays text (#406, #407)"
---

A Wanted movie row shows one release line from the dates the movie already carries: the date of the sort in use when the sort is In cinemas, Digital release or Physical release, otherwise the Digital release, else the Physical release, else the In cinemas date. The sorted date comes first in the sense that it is the one shown; the other two are not repeated, so the row keeps its size at 320 dp and 200% text. The line names the kind in words ("Digital release: 20 Mar 2019"), uses the compact form of the display preferences for the text and the full local-format day for the spoken label, and reads "Upcoming Digital release: ..." while the date is still ahead. The date is taken as the calendar day Radarr sent (its UTC day) and not shifted by the device's zone, so a release never reads a day early or late. A movie whose sorted date is unknown falls back to the default order. Unknown dates are omitted, and a date before the year 1900 (the `0001-01-01` Radarr sends for "no date") counts as unknown, so the row never shows it. The state line and colour are unchanged, so a movie not yet released keeps the Unreleased colour.

The calendar agenda tiles and the imported-today rows show `PosterThumbnail` for a movie (or any non-episode item) that carries an image, inside the same `StateLeading` as before so the state badge stays; an item without an image keeps its icon.

The week guide row header (`week_grid.dart`) does not get the poster. The header column is a narrow, fixed-width label beside seven day cells; a 2:3 poster of a useful size next to a title that wraps at 200% text would take the width from the day cells or the title, and Sonarr's header shows no artwork either. The agenda and the downloaded list, which are where a row has room, carry the posters.
