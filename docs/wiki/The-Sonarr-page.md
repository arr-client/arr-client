# The Sonarr page

Open a Sonarr service from its tile on Home. The tile is quiet: it shows what is downloading, new today and coming up as plain numbers, and says "Not reachable" or "Sign in again" when that is so. It has no counts of trouble; downloads that need a look are the chip on Activity (see [The queue and downloads](Queue-and-downloads)). Pulling Home down reads it again. Its page shows, from the top:

- **Now and next**: a row of cards for what is on air at this moment and what airs next, soonest
  first. An episode is on air from its air time until its runtime is over (an hour when Sonarr does
  not know the runtime). Each card has a picture, a short time ("Today 21:00", "Tomorrow 20:00", "Tue 8 Dec") and
  the title. The state is a coloured card and a round icon on the picture (Downloaded green,
  Downloading purple, Missing red); the word is written only where colour and icon could be read two
  ways (Not yet aired, Unmonitored, Needs attention), and the icon says it aloud and as a tooltip.
  The colour key sheet lists every state. Tap a card for the episode. **Open calendar** leads to the calendar.
- **Downloading now**: what is in the queue of this Sonarr, with a bar and the percentage. Tap a
  card for the queue entry.
- **Missing**: the episodes that have aired, are monitored and are not on disk, newest first, up to
  8 cards, with a line that says how many are missing in all and **See all missing**, which opens
  the Wanted list. Each card has the series picture (a plain placeholder when third-party artwork
  is off in Settings), the series, the season and episode, how long ago it aired, and a red card,
  icon and the word Missing. Tap a card for the episode. **Search** under a card asks Sonarr to
  search for that one episode, as the search button of a Wanted row does, and says so; while it is
  being sent the button reads Searching and cannot be tapped again. An episode that is already in
  the queue is not here (it is under Downloading now). The block is not on the page while nothing is
  missing; if it cannot be read it says so with **Retry**.
- **New for you**: the episodes that arrived in the last 7 days, newest first. The app does not know
  what you have watched, so this is what was downloaded lately, not what is unseen.
- **This week**: how many episodes aired this week, how many of them are downloaded and how many are
  missing, a sentence that tells it, and one pair of bars for each day (outline for aired, solid for
  downloaded).
- **Missing episodes** opens the list of what Sonarr wants. **Downloading** opens the queue.
- **Statistics** opens the statistics screen (below).
- **Import existing series** adds the series that are already in folders on the server (below).
- **Discover shows** opens shelves of shows you do not have; it is on the page only when the profile
  has a Seerr, see [Discover shows](Discover-shows).
- **Import lists** opens the lists Sonarr takes shows from (below).
- **Status** opens the status screen (below).
- **Server commands** (in the list of shortcuts) opens Update all, RSS sync and Search all missing
  (below). The library has the same button in its toolbar.

Each part reads on its own: if one cannot be read it says so and offers **Retry**, and the others
stay. Pull down to read everything again. The page does not read on a timer.

## A series

The page opens with the series' fanart across the width, darkened at the bottom so the title is easy to read: the series' logo where Sonarr has one, otherwise the title in large letters. With third-party artwork turned off, or where there is no fanart, the page opens with the title in large letters on a plain panel and the app asks for no picture. Right under it one main button chosen by what the series needs, then the poster, the years, network, runtime and certification, the rating and up to two genres. The button is: **Search automatically** when episodes are missing (the same automatic search as before), or, as words with an icon and no button, **Downloading**, **Airs tonight at 20:30**, **Available** or **Unreleased**. Monitoring and interactive search are still under it. With animations turned off in Android the picture appears at once.

The top of a series shows what Sonarr's own header shows: a status chip (Continuing, Ended,
Upcoming or Deleted, each with an icon and a word; tap it for what it means), the years it ran
(`2008 - 2013`, or `2019 -` while it continues), network, runtime, certification, rating, size on
disk with the number of episode files, and the previous and next airing (tap one to switch between
"in 3 days" and the exact date). **Links** opens TheTVDB, IMDb, TheMovieDB, TVmaze, Trakt or
MDBList in your browser; the app never contacts those sites itself and no link carries a key.
**More actions** on a series has a **Colour key** that names every state colour (Missing, Downloading, Downloaded, Partly downloaded, Needs attention, Unmonitored, Unreleased) with its icon and what it means. A complete series is green whether it continues or has ended; the Continuing or Ended word says which.
**Requested in Seerr**: when the profile has a Seerr and Sonarr gives the series' TheMovieDB number, the page reads that title from Seerr once each time it opens (and again on refresh) and, if a request exists, says "Requested in Seerr by (name)" with the state as a word, an icon and a colour (Waiting for approval orange, Approved purple, Available green, Declined and Failed red). Tap it to open the title in Seerr. An account that may not see other people's requests sees only its own, and nothing is shown for a series nobody requested. If Seerr cannot be read the page says "Seerr could not be read" in orange with **Retry**, and the rest of the page is unaffected. A series without a TheMovieDB number shows no line; nothing is searched by name. With several Seerr services the first that knows the series is shown, with its name. Nothing is sent to Seerr from this page; **Request** stays on the Seerr screens.
**Previous series** and **Next series** at the bottom of the page open the series before and after this one in your library, in title order (the order of the library's Title sort), and are left out at the ends. They read the library the app saved on the phone and ask the server for nothing; until the library has been opened once on this phone they are not shown. They replace the page, so **Back** returns to where you came from.
**Alternate titles** lists the other names with their season and source. A long plot folds with
**More**. **Show more details** adds genres, original language, series type, quality profile, tags
and the path; the path is shown only, it cannot be edited here.

### Edit and delete a series

**More**, then **Edit series** opens Monitored, Monitor new seasons (all new seasons or none),
Series type (Standard, Daily, Anime), Use season folders, Quality profile and Tags. The series
folder is shown below them and never changes: the app does not move a series' files or change its folder.
**Save changes** is available once something differs; only the fields you changed are written and
everything else the server keeps is sent back as it was. Closing with unsaved changes asks whether to
discard them.

**More**, then **Delete series** names the series, its folder, how many episode files it has and
their size. **Delete files** is off at first; turning it on says in words that the files and the
folder are permanently deleted from the server's disk. **Add import list exclusion** is off at first.
When the server has deleted the series, the app returns to the library.

### Seasons

Every season is a card, newest first with Specials last. A card shows the season poster (the series poster where Sonarr gives none), its name, how many episodes it has of those wanted ("6 of 8 episodes") with a bar, its state as a word, an icon and a colour (Downloaded green, Downloading purple, Missing red, Partly downloaded amber, Unmonitored grey), and the size on disk. Tap the card to open it: it then lists the total, the monitored episodes, the episode files and the size, and **Episodes** opens the list of the season. **Expand all** and **Collapse all** open or close every season; the app keeps your choice for each series while it runs, and only the newest season is open at first.

Each card has its own **Monitored** switch. While the series itself is not monitored the switches are off and say why, as Sonarr does. The menu of a card (the three dots) has **Search season**, which asks first and says it searches the monitored episodes and may grab a season pack, **Interactive search** for the season pack and its episodes, **Season history** and **Episodes**. **Search season** is off, with its reason ("Monitor the series to search this season", "This season has no monitored episodes"), when the series is not monitored or the season has none to look for. A season with no episodes says so and has no actions. A series Sonarr has no seasons for shows the warning "No episode information is available".

### Episodes of a season

Every episode is a row with its picture, its number and title, the air date with how far away it is ("in 3 days", "2 years ago"), and a status with an icon, a word and a colour, in the order Sonarr uses: **Downloading 42%** (in the queue), **Grabbed**, **Downloaded as HDTV-720p**, **To be announced** (no air date), **Not monitored**, **Missing** (aired, no file) and **Not aired yet**. A file below the profile's cutoff is marked **Cutoff not met**.

The title carries a marker where Sonarr knows one: **Series premiere**, **Season premiere**, **Midseason finale**, **Season finale**, **Series finale** or **Special**. When the series uses scene numbering the row also says "Season 2, episode 5 as scene" and flags numbering Sonarr has not verified. **New** marks what arrived since you last looked.

**Row details** (above the list) chooses what else each row shows: runtime, languages, audio and video codec, release group, custom formats with their score, file size and the path of the file. The choice is kept for the profile.

Each row has three buttons: a monitor switch, **Search** (automatic) and **Interactive search**. The monitor switch is off and says why while the series is not monitored. Tap the row for the episode. You can also swipe a row of the list of a season: towards the end of the line (right, in a left to right language) searches for it and towards its start turns its monitoring on or off, each as its button does. The buttons stay. In the lists of wanted episodes, where a swipe changes the tab, there is no swipe: press and hold a row to select it, and use **Monitor selected**. In both lists a screen reader offers search and monitoring in its actions menu (monitoring asks first in the wanted lists).

### The episode page

The page opens with the episode's picture (the series poster when it has none), its title, its number (with the absolute number for anime, the date for daily shows and "as scene" numbering where the series uses it), the series as a link, and the status of the row with its icon, word and colour and its markers.

The airing line says it in words: "Aired 3 days ago" or "Airs tomorrow at 21:00", then the exact air date, the network and the runtime. The monitor switch, **Search automatically** and **Interactive search** are under it, then the overview.

A monitored episode that is Missing, or whose file is below the quality cutoff, also says when Sonarr last searched for it: "Last searched 3 days ago" with a search icon (tap it for the exact time), or "Never searched" in grey with a search-off icon. It uses your relative date and 24 hour choices, and nothing is asked for it. Only Sonarr 5 and later tell the app that an episode was never searched for, so on Sonarr 4 the line appears only when the server sent a time and is otherwise left out: an absent field is never read as "never". While the page reads the episode again, or when that read failed, the line adds "as last read" and the age of what is shown. A downloaded episode at its cutoff, an unmonitored one and one that has not aired show no line.

The **File** card shows what the server knows about the file: the path (it cannot be changed here) and the path inside the series folder, size, quality with whether the cutoff is met, languages, video (codec, resolution, bit depth, dynamic range), audio and its languages, subtitles, run time, release group, scene name, custom formats with their score, indexer flags and the date it was added. A line the server did not send is left out, so an older server shows fewer lines, never blanks. **Manage episode files of this series** opens the list of files; **Delete file** asks first.

**History** lists what happened to this episode. **Previous episode** and **Next episode** at the bottom step through the season, in episode order, and are left out at its ends.

## Episode files

**Manage episode files** (in the menu of a series, and under a season) lists every file of the
series or of that season: its path inside the series folder, the episodes it holds, quality,
languages, release group, size, and whether its quality meets the profile's cutoff ("Cutoff met" or
"Cutoff not met", each with an icon and a word). Tick files, or use **Select all**. The info button
of a file opens its facts: the full path (shown only), custom formats and score, video, audio,
subtitles, when it was added and its scene name.

With files ticked, **Change quality, language or release group** opens a form: leave a field alone
to keep it. After you review it, one request sets the choices on every ticked file. Only what the
server records about the files changes: the files on disk are not renamed, moved or touched.
**Delete selected files** names the files and what follows (the episodes stay in the library and
may be downloaded again) and asks you to confirm; it cannot be undone. If a request fails, the
files stay in the list, marked "Last action failed", with the reason, and stay ticked.

## Rename files

Renaming is offered only when **Rename Episodes** is on in Sonarr's naming settings. When it is off,
Sonarr would keep the file names but still move files into the season folder (or out of it, for a
series without season folders), so the app reads the setting first, lists nothing, sends nothing and
says why. It does the same when the setting cannot be read. The setting is read again just before
every rename, and the app never changes it. With the setting on, a rename can move a file from a
folder of its own into the folder the naming settings name, inside the same series.

**More**, then **Rename files** (on a series), or **Preview rename** in the menu of a season, asks the server which episode files it would rename to match its naming settings, and lists them: the episodes each file holds, its current name and the name the server would give it, with the part that changes marked (struck through in the old name, bold and underlined in the new one, each with a colour). Every file is ticked; untick the ones to leave alone, or use **Select all** and **Clear selection**. When nothing differs the screen says "Nothing to rename".

**Rename N files** asks you to confirm: the server renames the files on its own disk to match its naming settings, may move them to another season folder of the same series, and the app cannot undo it. Before anything is sent the app reads the preview again; if the server now lists other names, nothing is renamed and the screen says the preview is out of date, with **Check again**. Then one request renames the ticked files and the screen follows it (waiting, renaming, done or failed, each with an icon and words) and reads the list again. If the answer to the request is lost, the app does not send it again: it reads the list again so that you can see what is left. The app never changes a series' path and never moves files to another series or root folder; that stays on the server.

## Change several series at once

Press and hold a series in the library to start selecting, then tap others. The bar offers **Search**,
**Edit**, **Monitoring**, **Rename files** and **Delete**. Each one shows what it will do and sends
nothing until you confirm. Select series of one or several Sonarr services: the request is sent once
to each service, and titles of a service that cannot do the action are listed as "not supported by
that service, not sent".

- **Edit**: every field starts at **No change** and only the fields you choose are sent: monitoring, quality profile, tags (add, remove or **Replace all tags**), monitor new seasons, series type and season folders. A confirmation names the count and each change, and says that paths, folders and files on disk are not changed. A root folder cannot be chosen, because that would make the server move files.
- **Monitoring** is Sonarr's Season pass: All, Future, Missing, Existing, Recent, Pilot, First season,
  Last season, Monitor specials, Unmonitor specials and None, each with its description. It sets
  which seasons and episodes of every selected series are monitored. Paths and files are not changed.
- **Rename files** asks the server to rename the episode files of the selected series to match its
  naming settings. The server does it on its own disk, in the background, and the app cannot undo it.
  A service with renaming off, or whose naming settings cannot be read, is named with the reason and
  gets nothing.
- **Delete** shows how many series, how many episode files and how much space they use. **Delete
  files** and **Add import list exclusion** are off at first; turning on **Delete files** says in
  words that the files and folders are permanently deleted from the server's disk. The red button
  stays off until you tick that you understand the series are deleted. The same delete is in the
  menu of one series. (Removing several entries from the download queue is a separate action, see
  [The queue and downloads](Queue-and-downloads).)

If the answer does not arrive, the app does not send again: it reads the library again and says the
titles "may not have been changed". If a service refuses, the titles are listed with the reason and
stay selected. Moving series to another root folder is not offered: the app never moves files or
edits the path of a series.

## Server commands

**Server commands** (on the Sonarr page, the sync button in the library toolbar and the sync button of the calendar) lists three
things Sonarr's own toolbars offer. They run on the server, not on the phone, and keep going if you
close the screen. Each one asks first and says what it does and what it costs:

- **Update all** refreshes every series from its metadata source and scans each series folder. It
  can take several minutes, longer with a large library, and the server is busy meanwhile.
- **RSS sync** asks every indexer for its newest releases and grabs any that match a wanted episode.
  It counts as one request to each indexer.
- **Search all missing** searches every indexer for each missing monitored episode and may download
  what it finds. The question gives the number of episodes; when Sonarr cannot say it says so. It can
  queue hundreds of searches and use up the daily search and grab limits of your indexers, which can
  get them to block Sonarr. With nothing missing the app asks nothing and says so.

After you confirm, a message says the command **started**, is **already running** or **failed**, or
that the answer was lost and **the outcome is not known** (then look under Running now on the status
screen before trying again). The app checks what is running before it sends, so a command that is
already queued or running is not sent twice. Each command shows its state as an icon, a word and a
colour: **Sending**, **Queued**, **Running**, **Done**, **Failed** or **Outcome unknown**. While a
command is queued or running its button is off, also when it was started from somewhere else. A
refresh of one series holds Update all too, as it does in Sonarr. Search for missing in the calendar
is not part of this yet.

## Import existing series

**Import existing series** on the page of a Sonarr lists the folders of a root folder that Sonarr
has no series for. Only folders the server itself reports are listed; the app never browses the
file system. Choose the root folder in **Options for every series you add**, with the monitoring,
series type, season folders, quality profile and tags that every new series gets. **Search for
missing episodes** is off here whatever you chose when adding one title.

Each folder is looked up by its name and shows the best match with its poster and one state, always
a word with an icon and a colour: **Matched** (the name is the title), **Check this match** (the
best guess, not ticked until you tick it), **No match**, **Already in library**, **Could not look up**
(with **Look up again**), then **Adding**, **Added** or **Not added** with the reason. **Change
match** opens a search where you can type another name, or `tvdb:` and a number, and choose the
series. Only ticked folders are added; **Select matched** and **Clear selection** change many at
once. A series chosen for two folders is added once.

**Add 3 series** asks first, names the count and the service, and says that nothing is moved,
copied or renamed: each series is added pointing at the folder it was found in. The result of each
folder is listed; **Retry** adds again only those that were not added. The app does not change the
path of a series that is already in the library.

## Import lists

**Import lists** shows the lists you set up in Sonarr (Trakt, Plex, IMDb, custom and the others),
read only. Each one says in words, with an icon and a colour, whether it **Adds automatically** or
**Does not add automatically**, and gives its name, what kind of list it is, what Sonarr monitors for
the shows it adds, whether it searches for missing episodes, the series type, whether it uses season
folders and the root folder it adds to. The app reads nothing else of a list: no address, token or
other setting. Sonarr adds the shows of a list itself and gives no way to read what a list holds, so
the app cannot offer them for adding; lists are changed in Sonarr.

## Statistics

The **Statistics** button opens totals and charts for this Sonarr.

- **Totals**: series (monitored and complete), seasons (not counting specials), episodes (and how many are
  monitored), episode files (and the share of all episodes), missing episodes (and how complete the
  wanted ones are) and the size on disk with the average size of a file. Each total is a button (it
  shows a small arrow): the others open the library of this Sonarr, and **Missing** opens the Wanted list.
- **Activity over time**: choose 7, 30 or 90 days. One chart sets the episodes that aired against the
  ones that are downloaded now (outline and solid bars, a day each, a week each for 90 days). A second
  chart shows how much was downloaded, from the files Sonarr imported, with the size Sonarr reports for
  each. Where Sonarr gives no size the chart counts files instead and says so.
- **Library**: series by status (Continuing, Ended, Upcoming, Deleted) and by type (Standard, Daily,
  Anime), and series by quality profile, tag, network and genre, each as a ring (donut) chart of the
  eight biggest and the rest as **Other**, with a legend beside or under it that gives each slice a
  word, a count and a percent. Episodes by state (Downloaded, Missing, Unaired or unmonitored) keep
  their state colours (red, green and blue-grey) because they are states; the other charts use a
  separate set of colours that mean nothing by themselves. For tags and genres a series can be in
  several slices, so the percent is of the slices, not of the series.

- **Most missing**: after the episodes chart, a card of the ten monitored series with the most missing
  episodes (episodes that aired, are monitored and have no file), biggest gap first, ties by title.
  Each row has the poster (a placeholder while third-party artwork is off), the title, "N episodes
  missing" in red with the Missing icon and a bar of missing against wanted episodes; tap a row to
  open the series. A line under the card counts the other series that miss episodes and the missing
  episodes of unmonitored series, which are left out. The card is counted from the library the app
  already read, with no new request. If that library is a day old or could not be refreshed, the card
  says the figures are saved and how old they are. It is left out when no monitored series misses an
  episode, and when the library was not read.

Tap a slice or a legend row (for example Drama) to open the library of this Sonarr with only that
value chosen. The choice shows as a chip above the list, and you clear it with the chip. It is
temporary: your saved filters come back the next time the app starts, and changing the sort or the
layout does not save the chosen value. A slice that the library has no filter for (Other, or an
Unknown status) is not a button and shows no arrow.

**Show as table** swaps a chart for a table of the same numbers, which a screen reader reads row by
row; each legend row is also read as one sentence, "Open 12 series in Drama". State is always a word
and an icon as well as a colour. The screen reads the series list, the calendar and the history once when opened; changing
the days does not read again. Pull down to read again.

## Status

The **Status** button opens what Sonarr shows under System > Status, read only. Nothing here changes
the server: there is no Test, Restart, Shut down or Update.

- **Health**: every problem Sonarr reports, worst first (Error, Warning, Notice), each with its icon,
  its level as a word, the sentence (a message that Sonarr sends as a translation key is translated)
  and the check it came from. The open button leads to the Servarr wiki page for that check in your
  browser, and only when the link is a web page.
- **Disk space**: each disk with what is free of the total and a bar. A disk is marked as Sonarr marks
  it: "More than 80% used" is a warning and "More than 90% used" is a danger; below that it says
  "80% used or less". A disk whose size Sonarr does not report shows only its free space.
- **Root folders**: each folder Sonarr stores series in, whether it is accessible, its free space and
  how many unmapped folders it holds (folders on disk that belong to no series), when the server says.
- **Running now**: what the server is working on (Running) or has queued (Queued) with the time it
  started, for example an RSS sync or a refresh. Finished tasks are not listed.
- **About**: version, branch, build time, package (a web page it names has an open button), runtime, operating system, Docker or container,
  database and its migration, app data and startup folders, URL base, mode, when it started and for
  how long it has been running.

Each block reads on its own: if one cannot be read it says so and offers **Retry**, and the others
stay. Pull down, or use the refresh button, to read all five again. Every state is a word and an
icon as well as a colour.

Under **More about this server** the status screen has three more read-only pages.

### Scheduled tasks

What Sonarr shows under System > Tasks. **Running now** lists what the server is working on or has
queued. **Scheduled** lists every task Sonarr runs by itself, such as RSS sync, with how often it
repeats, when it last ran and how long that took, and when it runs next. A task is **Running** or
**Queued** when the server is doing it now, **Overdue** when its next run is more than five minutes
past, and **Scheduled** otherwise. A task that has not run since the server started says so. There
is no Run now button here.

### Updates

Says **Up to date**, **Update available** or **Update state not known**, the version the server runs,
the latest version and when it was released, and for each version what is new and what was fixed, as
text. The latest version is open and the others fold. **Update on the server** says that this app
cannot apply an update: that is done on the server itself.

### Events

The warnings and errors the server logged, newest first, as Sonarr's System > Events. Choose
**Warnings and errors**, **Errors only** or **Everything**. Each event has its level as an icon and a
word, the time and the part of the server that logged it. Tap one for the whole message, the
exception text and **Copy**. Events come 50 at a time with **Show older events**, up to 500; older
ones stay on the server. There is no log file download, and nothing is deleted.
