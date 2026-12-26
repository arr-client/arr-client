---
date: 2026-12-26
title: "Swipe an agenda row to search it (#714)"
---

A row of the calendar agenda that offers the search of the long press menu (a missing episode, movie, album or book of a service that can search) can also be swiped towards the end of the line to start the automatic search at once. It is the same search as the menu's Search: it goes through `ReleaseSearch`, `WantedSearches.sendTargets` and `runAction`, so the wording of the result, the block on a second search to the same service, and the read of the calendar after an accepted, unknown or gone answer are the same. No new write, no new allow-list entry.

The swipe is offered by `ReleaseTile(swipe: true)` and only the agenda sets it. A swipe towards the start is not used. The month list and the week guide do not set it, because their tabs change by swipe. Upcoming on the service page does not set it either: that section is only built for a service page without a dashboard, and every module that offers a calendar also offers a library, so the row is never shown on a real device. A row that offers no search has no swipe and says nothing. The row stays where it is after the swipe, with Search and an icon behind it while it is dragged, so the action is never colour only.

The swipe is never the only way: the long press menu and the two screen reader actions of the row stay, and the row has no new permanent button.

Still not done, so #714 stays open and the parity row stays Partial: a spoken "already queued", because the app does not read the queue before it sends and the server answers an accepted command either way.
