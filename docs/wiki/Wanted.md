# Wanted

**More**, **Wanted**, or **Missing episodes** on the page of a Sonarr, lists what the services are
looking for. It has two tabs: **Missing** (monitored items that have no file) and **Cutoff unmet**
(items whose file is below the quality profile's cutoff). Each service answers on its own: if one
cannot be read it says so and offers **Retry**, and the others stay. **Show more** reads the next
part of a long list.

Each row shows the picture, the title (for an episode the series, `S02E05` and the episode title),
when it aired, the quality against the cutoff on the second tab, and, for Sonarr, when it was last
searched: **Last searched 3 days ago**, or **Never searched**. With relative dates off in
[Settings](Settings) it reads the date and time instead. Its colour, icon and word say its
state. Tap a row to open the episode. The search button of a row searches for that item.

## Sort and filter (Sonarr)

With a Sonarr in the list there are two buttons above it.

- **Sort**: series A to Z or Z to A, air date newest or oldest first, or last searched, longest ago
  first or most recent first. "Longest ago first" puts what was never searched at the front, which
  is the quickest way to find what Sonarr has not tried.
- **Filter**: **Monitored** (the default) or **Unmonitored**. Unmonitored shows the episodes Sonarr
  is not looking for.

The choices are kept for the profile. Other services keep their own order and have no such buttons.

## Search and monitor several

Press and hold a row to start a selection, then tick more rows (or use **Select**). The bar offers:

- **Search selected**: asks first how many items it will search and on which service. The indexers are
  searched for each item and downloads may start. The question says how many of them are not
  released yet and how many are already downloading.
- **Monitor selected** (on the Unmonitored filter) or **Unmonitor selected** (on Monitored), Sonarr
  only: asks first, then tells Sonarr to look for these episodes again, or to stop looking for them,
  in which case they leave this list. Files are never touched. When the selection reaches several
  services, the question has one line per service, and an item of a service that cannot do this (a
  movie, or a service without these controls) is listed as not supported and not sent. Items that
  were not sent, including those of a service that was changed meanwhile, stay selected; the others
  leave the selection.

**Search all** is a button in the header of each service, shown when nothing is selected. It searches every item of that service, after it has read the whole list (with the sort and filter in use). It asks first, saying how many items it will search and that the indexers are searched for each item and downloads may start, with how many are not released yet and how many are already downloading. The warning about the limits of your indexers is on the **Search all missing** server command, see [The Sonarr page](The-Sonarr-page).

If the connection breaks while a search is sent, the app says the search may or may not have
started and does not send it again by itself. Check the queue first.

## Swipe and screen readers

The wanted lists have no swipe, because a swipe changes the tab. With a screen reader each row offers
search and monitor in its actions menu; monitoring asks first. Swiping a row to search it or to
change its monitoring is in the episode lists of a season, see [The Sonarr page](The-Sonarr-page).

Back to [Home](Home).
