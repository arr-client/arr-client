# Wanted

**More**, **Wanted**, or **Missing episodes** on the page of a Sonarr, lists what the services are
looking for: the episodes Sonarr wants and the movies Radarr wants. It has two tabs: **Not here yet**
(monitored items that have no file) and **Could look better** (items whose file is below the quality
profile's cutoff). Items show as a wall of posters, two or more to a row by the width of the screen,
each with a state chip (an icon and a word such as Missing) and one line with the episode number and
the date it aired, or the date of the release. Press and hold a poster for **More actions**: look for
it, monitor or unmonitor it, or start a selection. The one filled button of the page is **Look for these**.
The three dots at the top of the list open a sheet with **Select**, **Show as a list** (or **Show as
posters**), the sort and the filter. The list is the same rows as before; the choice is not kept
when you leave the page. Each service answers on its own: if one
cannot be read it says so and offers **Retry**, and the others stay. **Show more** reads the next
part of a long list.

Under each service's name a coloured chip with an icon says how many are missing ("412 episodes missing", "7
movies missing") or, on the second tab, how many could look better, as the server counts them with the
filter in force. Beside **Show more** the list says "Showing 20 of 412", and the button is read with how
many remain. Each tab carries the number, the sum of the services ("Not here yet 412"), and a screen reader
reads "Not here yet, 412". While a list is read again or after a read failed the number says "as last read"
and the notice above the list gives its age. A service that gave no total
shows no number rather than 0. Refreshing, searching or changing monitoring reads both tabs again, so
the number on the other tab is not left behind. After an item leaves the library and the list cannot
tell whether it was on it, the number says "as last read" until the next read. In select mode the bar says "2 selected of 412".

Each row shows the picture with a round state icon on it, the title (for an episode the series, `S02E05` and the episode title; for
a movie the title and year), when an episode aired in a short form ("Yesterday", "Fri 4", "Tue 24 Nov"), for a movie one release date with its kind in words ("Digital release: 20 Mar 2019"; the date the list is sorted by when it is sorted by In cinemas, Digital release or Physical release, otherwise the Digital release, else the Physical release, else the In cinemas date; "Upcoming Digital release: ..." while it is still to come; nothing when the movie has no known date), the quality against the cutoff on the second tab,
and when it was last searched: **Last searched 3 days ago**, or **Never searched**. Sonarr always
says so. Radarr says so from version 7.0; version 5.6 does not record a search time for movies (versions in
between were not checked), so rows of an older Radarr say nothing about it unless the movie carries a
time. Lidarr says so from version 2.6.3; rows of an older Lidarr say nothing about it. With relative dates off in
[Settings](Settings) it reads the date and time instead. Its colour and icon say its
state, and a screen reader says the word. Tap a row to open the episode. The search button of a row searches for that item.

An album or book that is on disk but below the quality cutoff is also marked on its own page: an orange
line with an upgrade icon says how many of its files are below the cutoff and offers **Search for
upgrades**. The line comes from the files the page already read, so there is no line while they load or
when they could not be read; see [Music and books](Music-and-books).

## Sort and filter

With Sonarr, Radarr or Lidarr in the list there are two buttons above it.

- **Sort**: Sonarr offers series A to Z or Z to A, air date newest or oldest first, and last searched,
  longest ago first or most recent first. Radarr offers title A to Z or Z to A, in cinemas, digital
  release and physical release (newest or oldest first), and last searched (Radarr 7.0 and later;
  5.6 records no search time, so the order is not offered there). Lidarr offers title A to Z or Z to A,
  release date (newest or oldest first), artist A to Z or Z to A, and last searched (Lidarr 2.6.3 and
  later); there is no date-added order because an album record has no such date to show.
  **Added**, newest or oldest first, is offered for Radarr 5 only, because Radarr 7.0 ignores it on
  these lists and would answer in title order. With a Sonarr and a Radarr in the list the menu holds
  the orders of both, and a service that does not have the chosen order keeps its own default (air
  date newest first for Sonarr, title A to Z for Radarr), so in that case the order named on the button
  is not the order of every list. "Longest ago first" puts what was never searched at the front, which
  is the quickest way to find what a service has not tried.
- **Filter**: **Monitored** (the default) or **Unmonitored**. Unmonitored shows what the service is
  not looking for.

The choices are kept for the profile. Other services keep their own order and have no such buttons.

## Search and monitor several

Press and hold a row or poster to start a selection, then tick more (or use **Select** in the three dots sheet). The bar offers:

- **Look for these**: asks first how many items it will search and on which service. The indexers are
  searched for each item and downloads may start. The question says how many of them are not
  released yet and how many are already downloading.
- **Monitor selected** (on the Unmonitored filter) or **Unmonitor selected** (on Monitored), Sonarr,
  Radarr and Lidarr: asks first, then tells the service to look for these episodes, movies or albums again, or to
  stop looking for them, in which case they leave this list. Files are never touched. When the
  selection reaches several services, the question has one line per service, and an item of a service
  that cannot do this (a service without these controls) is listed as not supported and not sent. Items that
  were not sent, including those of a service that was changed meanwhile, stay selected; the others
  leave the selection.

**Look for these**, with nothing selected, searches every item of every service on the tab, after it has read each whole list (with the sort and filter in use). It asks once, naming how many items it will search on each service and that the indexers are searched for each item and downloads may start, with how many are not released yet and how many are already downloading. While a search is on its way to a service the button is off. The warning about the limits of your indexers is on the **Search all missing** server command, see [The Sonarr page](The-Sonarr-page).

If the connection breaks while a search is sent, the app says the search may or may not have
started and does not send it again by itself. Check the queue first.

## Swipe and screen readers

The wanted lists have no swipe, because a swipe changes the tab. With a screen reader each row offers
search and monitor in its actions menu (monitor only where the service can); monitoring asks first. Swiping a row to search it or to
change its monitoring is in the episode lists of a season, see [The Sonarr page](The-Sonarr-page).

Back to [Home](Home).
