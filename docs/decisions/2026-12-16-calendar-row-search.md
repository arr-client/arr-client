---
date: 2026-12-16
title: "Search a missing item from a calendar row by long press and screen reader actions (#714)"
---

A calendar row that reads Missing offers a long press menu with Search and Interactive search, and the same two as custom screen reader actions named with the title. This covers the agenda and month rows, the Home Upcoming rows and the cells of the week guide, which share `ReleaseTile` and `GuideCell`.

Eligible rows: an episode whose status is Missing (aired, monitored, no file, not downloading), and a movie, album or book of state Missing, when the instance has the command capability and it supports the search of that item. Every other row has no menu and no action, and says nothing; a long press on it is a tap, as before.

Search reuses the existing search command through `WantedSearches.sendTargets`, the same notifier the Wanted rows use, so a second search to the same service is not offered while one is being sent. It is the confirmation-free single search of the series page and of the Wanted rows; the result is the same snackbar wording (accepted, or the service name and the reason). Interactive search pushes the existing releases route. No new write, no new allow-list entry.

There is no swipe: the calendar tabs change by swipe, as in Wanted, so a row swipe would fight the tab swipe. There is no new permanent button and no monitor toggle. The menu is a bottom sheet whose entries are at least 48 dp high, tested at 320 dp, 200% and 300% text in light, dark and true black. The row says through its long press hint that it has a menu.

After an accepted search, and after a refusal that says the item is gone, the calendar read is requested again through `calendarRefreshProvider`, so the agenda, the month list, the week guide and Upcoming on Home read the services again. A failed search does not trigger a read. The row changes only when the server has changed the episode, which for a search is usually later, when a release is grabbed.

What #714 asks for and this change does not do, so #714 stays open and the Sonarr parity row is Partial:

- No swipe to search on the agenda and Home Upcoming rows. Only the week and month views change tab by swipe; the agenda and Home rows could take a swipe, and that is left to a follow-up.
- No "already queued" message. The server answers an accepted command either way, and the app does not read the queue before it sends.
- No visible affordance. A long press is invisible; the row has the spoken long press hint and the screen reader actions, but no icon or button, because the issue says no new permanent button.
