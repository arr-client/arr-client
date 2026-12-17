# Finding and adding titles

## Browse your library

**Library** has a tab for each kind of library service in the active profile: Movies, Series, Music
and Books. You can filter by title, sort (title, date added, year, size on disk), filter by state,
monitoring, quality profile and tags, and switch between list and grid. A title opens its detail
screen, where you can edit it, search for releases, or delete it. Deleting asks first and says
whether the files go too.

A series shows **New 2** (a badge on its poster, or under its title in the list) when 2 episodes
were downloaded since you last opened it, and **Caught up** instead of Downloaded when every aired
episode is downloaded and nothing is new. A series you added in the last 7 days counts as new until
you open it. Opening a series and staying 2 seconds clears its badge; the series screen and the
season list keep showing which episodes were new until you leave. What you have seen stays on the
device and is not part of an export.

For Sonarr series the sort menu follows Sonarr's: title, monitored status, network, quality profile,
next airing, previous airing, date added, seasons, episode progress, episode count, latest season,
path, size on disk, rating, tags and year. Each key sorts in both directions and is remembered for
the profile. A series with no value for the key (no next airing, no network) comes last in both
directions and is never hidden. Each poster and row shows the one fact of the order in use, for
example "Next airing 12/20/2026". A row of chips above the list narrows it the way Sonarr's quick
filters do: All, Monitored, Unmonitored, Continuing, Ended and Missing (series with episodes that
have no file). One chip is on at a time. The **Filters** sheet also narrows a Sonarr library by
network, genre, series type (standard, daily, anime), original language, series status
(continuing, ended, upcoming, deleted), year, certification, root folder, release group (of the episode files you have; a series with no files has none), number of seasons, when it was added (last 7 days,
last 30 days, last year, older) and when the next episode airs (within 7 days, within 30 days, later),
besides state, monitoring, quality profile and tags. A Radarr library has genre,
studio, certification, original language, movie status, collection, year, root folder and when it
was added. Each
choice shows how many series it would leave. Choices of one kind add up (any of them), and the
kinds apply together. Each filter in use is a chip under the quick chips; its cross removes just that
one. A value no series has now is not offered, and a saved one that vanished says "unavailable" and
hides nothing. A field with more than 12 values shows the first 12 and your choices, with **Show all** for the rest; one with more than 30 also has a **Search** box. The filters are kept for the profile. When nothing matches, **Clear filters** brings
the library back. Music and books keep the four sorts above.

For Radarr movies the sort menu offers title, monitored status, added, year, size, rating, runtime, in
cinemas, digital release, physical release, quality profile, tags and path; a movie with no value for
the key comes last in both directions. The quick chips are All, Monitored, Downloaded, Released,
Wanted and Missing. The movie library has the Grid, List and Overview layouts, the display options
and the colour key described below for the Series tab (year, runtime, rating, certification and the
release dates in place of the series facts), and a movie that is downloading shows a bar that moves.

When a combination of state, monitoring, quick filter and field filters is one you use often, **Save
these filters** in the **Filters** sheet asks for a name and keeps it under **Saved filters**. Its chip appears under the quick chips. Tap it to apply it and tap it again to clear it (it replaces the state, monitoring, quick and field filters, and keeps the title
you typed), or the bin beside it to delete it. A name already in use is replaced. Saved filters stay
on the device for the profile, are never sent to the server, and leave out the quality profile and
tag choices because those belong to one server.

The text field of the library finds a title by its name, by any alternate title (for a Sonarr series
or a Radarr movie) and by its TVDB, TMDB or IMDb id, typed whole; a year is found from three digits.

The Series tab has a **Layout** button with three views: **Grid** (posters, the default), **List**
and **Overview**. Overview shows each series as a card: the poster beside the title, its state (a
word, an icon and a colour), a three-line plot and the facts you choose. The same menu opens
**Display options** for the view you are in: poster size (small, medium, large; not for the list),
and switches for the title (grid), monitored, network, quality profile, previous airing, date added,
season count, path, size on disk, tags, a search button and a detailed progress bar (episode files
over episodes, with the numbers beside it; the progress bar is a series option, so it is not offered
for movies). Each view keeps its own choices, for each profile, and
**Use the defaults** puts them back. A fact a series has no value for (no network, no tags) is left
out of its card. The search button asks first, as a search of a selection does, and then follows the
search to its end. Music and books keep the grid and the list.

On a grid poster a bar along the bottom shows the episode progress, coloured by state, with the
state icon and the count (`9/10`, or `9+2/10` when 2 more episodes are in the queue); the detailed
progress bar display option turns it off. The **Layout** menu also opens the **Colour key**, which
explains every state with its icon, word and colour (Missing, Downloading, Downloaded, Partly
downloaded, Needs attention, Unmonitored, Unreleased), how to read the bar and a summary of the
library: series, ended, continuing, monitored, unmonitored, episodes, episode files and size on disk.
Every series tile of the Series tab also says in words whether the show is **Continuing**,
**Ended**, **Upcoming** or **Deleted**, with an icon, under its state. A complete show is Downloaded
(green) whether it continues or has ended, as in Sonarr, whose own bar shows a complete continuing
show as complete. The colour key on the series page is not built
([#327](https://github.com/arr-client/arr-client/issues/327)).

A long library (30 titles or more, with at least two groups) has a handle at the end edge of the
grid, list and overview. Drag it and a bubble shows where you are, following the sort: the first
letter of the title, the year, the month (added, next or previous airing), a size band (under 1 GB,
1 to 10 GB, 10 to 50 GB, 50 to 100 GB, over 100 GB) or the value of the key. Let go and the library
stops at the first title of that group. A tap on the handle opens the list of groups to pick from, and
with TalkBack the handle reads "Jump to letter" with the current group and moves to the next or
previous group with the increase and decrease actions. It works the same for movies, music and books.

To change several titles of one service together, start a selection and use **Edit** (monitoring,
quality profile, tags, and for series also monitor new seasons, series type and season folders) or
**Search**. Every field starts at "No change" and only the fields you choose are sent. Both show what
will change before they send anything. The edit of series never changes a series' folder and never
moves or renames files.

## Search and add

1. Press the search button on Home, Library or Discover. It appears when a service in the profile can
   be searched.
2. Type a name. Results come from every service that can look it up, with tabs by kind. A title you
   already have says where, and opens there. A movie from Radarr shows its year and studio, runtime,
   certification and genres, its release status (To be announced, Announced, In cinemas or Released,
   each with an icon, a word and a colour) and a rating with the site it comes from (IMDb, else TMDb).
   A series shows its network, seasons, status and rating. A fact the server did not send is left out.
   A title you already have also says what state it is in, next to the service name: a chip with an
   icon and a word (Downloaded in green, Missing in red, Downloading in purple, Needs
   attention in orange, Unmonitored, Unreleased), and a series says how many episodes are on disk,
   such as "34 of 40 episodes". If two services hold it, each says its own state. The state comes
   from what the app saved the last time it read that service's library, with no new request per
   result. When that is more than a day old or was never read, the line says "State not read" instead
   of guessing.
3. Choose a title you do not have, then **Add**. Pick the service, root folder, quality profile and
   the options of that service (for example monitoring, series type, minimum availability or tags),
   then **Add to** the service. **Search for it now** makes the service look for releases at once.

If a service has no root folder or quality profile, set them up on the server first. Seerr results
offer **Request** instead; see [Requests](Requests).

## Wanted and the calendar

**More** lists **Wanted** (missing, and below cutoff) with a search for one item, the selected items
or all of them, and a **Calendar** with an agenda, a month, a week and what was downloaded. A search
for many items asks first, as downloads may start. See [Wanted](Wanted) and [The calendar](Calendar).
Shows you do not have yet are on the **Discover shows** shelves of a Sonarr page, see
[Discover shows](Discover-shows). Sonarr's page also lists **Import existing series** for folders
that are on the server but not in Sonarr, see [The Sonarr page](The-Sonarr-page).

## Choose a release yourself

From a title's detail screen you can search the indexers and see the releases. A release the
server rejected, or could not match, needs a confirmation before it is grabbed. Searching can take up
to two minutes, and the results are not kept if you leave the screen.

Next: [The queue and downloads](Queue-and-downloads).
