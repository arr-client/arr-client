---
date: 2026-12-29
title: "Wanted reads as what you are waiting for, on a poster wall with one button"
---

Issue #984 renames the two tabs of Wanted to Not here yet and Could look better, shows the items as a wall of posters, and leaves one filled button, Look for these. Nothing was removed: per item search, monitor and unmonitor, filters, sort, paging, selection, Monitor selected and the confirm before a big search are all still there.

- **Tabs.** Not here yet and Could look better, with the counts, spoken the same ("Not here yet, 412"). The other words of the page that said jargon follow: "N movies could look better", "Nothing could look better." and the matching old-read line.
- **Wall and list.** The wall is the default and reuses the shape of the search wall (#936). The list rows are unchanged and are one choice away in the three dots sheet. The choice lives for the visit and is not saved.
- **One button.** Look for these replaces Search all and Search selected. With nothing selected it searches everything on the tab, on every service, after reading each whole list. It now asks once for all the services, with one line per service, instead of once per service, so a profile with Radarr and Sonarr gets one question and one confirm. With a selection it searches the selection. It is off while a search is on its way to a service. A screen reader hears whether it covers the list or the N selected.
- **Overflow.** Select, Show as a list or posters, the sort and the filter sit behind the three dots. Monitor selected and Cancel stay beside the count while selecting, since they act on the selection.
- **Relaxed: the overflow is a bottom sheet.** The issue said overflow menu. A popup menu ignored the width limit at 320 dp and 200% text and ran off the screen, so it is a sheet of 48 dp rows. The headings read "Sort: Air date, newest first" and "Filter: Monitored" so the current choice is named.
- **Relaxed: a short caption on the wall.** A poster shows the state chip and one line: the episode number (or the series of an album or book) and the date, without the words "Aired" or "Digital release". The words are in what a screen reader says, and the list rows keep them. The quality against the cutoff, and when it was last searched, stay on the list rows and in the quick sheet of a poster; the wall has no room for them at large text.
- **Relaxed: posters of episodes.** An episode shows the poster its server sends; when it sends none the card is the typographic tile.
- **Removed words.** The texts "Search all of Films", "Search selected" and "Search N selected" are gone from the ARB; the tests that named them were updated.
- **Not done.** The wall and list choice is not saved in the profile, and the integration tests were updated but not run here, since they need a device; CI shards 1 to 4 run them.
