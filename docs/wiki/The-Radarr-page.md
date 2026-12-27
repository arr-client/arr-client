# The Radarr page

Open a Radarr service from the services strip at the bottom of Home. The strip is quiet: each service has its name and a word, and says "Not reachable" or "Sign in again" when that is so. It has no counts; downloads that need a look are the chip on Activity (see [The queue and downloads](Queue-and-downloads)). Pulling Home down reads it again. Its page shows, from the top:

- **Needs attention**: shown only when there is something. Each download that will not import or has
  failed is a row with its title, what is wrong, and the state Needs attention (icon, word and
  colour); tap it for the queue entry. One more row counts the errors the server reports (for example
  "2 errors reported by the server") and opens the status page. Warnings and notices are not counted
  here; they are in the Health list below.
- **Upcoming releases**: a row of cards for the next releases in the coming 30 days, soonest first,
  starting today. A movie with three dates (in cinemas, digital, physical) has a card for each. Each
  card has the poster with a round state icon on it, the kind and a short day of the release ("In cinemas, Tomorrow", "Digital release, Mon 30"), and the title; the state word is written only for Unreleased, Unmonitored and Needs attention, as the colour and icon of the others say it. A release that has not
  come out yet is Unreleased even when Radarr already wants the movie; once its day has come a movie
  without a file is Missing. Tap a card for the movie. **Open calendar** leads to the calendar.
- **Downloading now**: what is in the queue of this Radarr and is under way, with a bar and the
  percentage, each with the movie's poster and name. Downloads that need attention are in their own list
  above, not here.
- **Missing**, after Downloading now: a shelf of the movies that are out, monitored and not on disk, newest
  release first (the digital release, else the physical, else in cinemas; a movie with no date goes last),
  up to 8 cards. Each card has the poster (a plain placeholder when third-party artwork is off in
  Settings), the title and year, "Released" and the year, and a red card, icon and the word Missing. A line
  gives the total of the Wanted list, "N on the Wanted list, including movies not out yet or in the
  queue". That is the figure Radarr counts: it also counts a monitored movie that is not out yet and a
  movie already in the queue, which the shelf leaves out (the first is Unreleased, the second is in
  Downloading now), so it can be larger than the cards. **See all missing**
  opens the Wanted list. Tap a card for the movie. **Search** under a card asks Radarr to search for that
  one movie, as the search button of a Wanted row does, and says so; while it is being sent the button
  reads Searching and cannot be tapped again. A movie that is not out yet is not here. The block is not on
  the page while nothing is missing; if it cannot be read it says so with **Retry**.
- **Recently added**: the movies that arrived in the last 7 days, newest first, with their posters.
- **This week**: the releases of this week (the first day of the week is the one you chose in the
  display settings): how many are Downloaded, Missing and Coming (a release dated after today without a file is
  Coming, not released, whether it is monitored or not), a sentence that tells it with the
  percent downloaded of the ones that came out, how many are in cinemas, digital and physical, a bar
  split by state and one pair of bars for each day (outline for releases, solid for downloaded). The
  bar uses the colours of the states: Downloaded green, Downloading purple, Needs attention orange,
  Unreleased blue-grey, Unmonitored grey, Missing red, and the words beside it say how many of each.
- **Your movies**: how many movies are in the library, how many are monitored, how many are on disk
  (with their size), missing and downloading.
- **Missing movies** opens the list of what Radarr wants. **Downloading** opens the queue.

When the profile has a Seerr, a **Discover movies** shortcut opens popular, trending and upcoming movies you do not have, with a Request button (see [Discover shows](Discover-shows)); without a Seerr it is not shown.

The shortcuts below the page (Library, Calendar, History, Search and add, Status and the others) are the
same as before. Nothing on this page changes the server and no path is editable.

Each part reads on its own: if one cannot be read it says so and offers **Retry**, and the others
stay. Pull down, or use the refresh button, to read everything again.

## Collections and extra files

On the **Discover** tab of a profile with a Radarr and no Seerr, the first row is **Finish the collection**: one poster for each collection of which Radarr holds some movies but not all, the fullest first, at most 20, each showing the earliest movie you lack with "Part of Alien collection, 2 of 5 held". A movie not out yet says **Not released yet** and its year. A tap opens the form to add the movie. The row is left out when no collection is part held, and a failed read says so with **Retry**.

**Collections** among the shortcuts of the Radarr page lists the collections Radarr knows from the movies
in your library (a film series, for example). Each card shows the poster, how many of its movies the
library has, how many are missing (a movie on Radarr's exclusion list is not counted), and whether the
collection is monitored, always with an icon and a word. **Movies** opens the list of the collection, each
movie with its year, runtime, release status and whether it is in the library. A movie that the library has opens its movie page when you tap it (the app finds it by its TMDb number in the library); one that it lacks, or that is excluded, does not open. If Radarr no longer has the movie, the app says so and stays on the collections.

- **Monitored** is Radarr's own setting for the collection: when it is on, Radarr adds the movies of the
  collection that you do not have the next time it refreshes collections, with the quality profile, root
  folder and minimum availability set for the collection. Turning it on or off changes that one setting and
  nothing else; the app reads the collections again to show what Radarr now holds.
- **Add N missing movies** appears on a monitored collection that lacks movies. It asks first, names the
  count and the collection and says whether Radarr will search for them, then tells Radarr to refresh that
  collection. Radarr 5.6 and 7.0 both add the movies then. The app does not trust the command's own
  answer alone: it reads the collections again and says how many movies arrived ("Added 3 movies", "Added
  1 of 3 movies. The server may still be adding the rest", or that none is in the library yet). It never
  sends the request a second time by itself. On a collection that is not monitored there is no button,
  because Radarr adds nothing for it; turn **Monitored** on first.

On the page of a movie that belongs to a collection, a **Collection** section shows the other movies of it as a strip of posters. Each has its title, its year and a state with an icon and a word: **Downloaded**, **Downloading** or another state of a movie that your library has, **Missing** for a released movie that you lack, **Unreleased**, or **On the exclusion list**. The movie of the page is marked **This movie**. Tap a movie that your library has to open its page; a movie that you lack says **Not in your library** and does not open. **Open collection** opens the Collections screen. The strip is one read of the collections and writes nothing; if it fails, the section says why and offers **Retry** and the rest of the page stays. If the library saved on your phone is more than a day old, the movies that your library has read **In your library** instead of a state, with a line saying so; open the Library to refresh them. A collection of more than 40 movies shows the first 40, and the movie of the page is always one of them. With third-party artwork off the posters are placeholders.

The app does not change the root folder, quality profile, tags or path of a collection, and nothing is
moved.

A movie's page lists its **Extra files**, the files Radarr keeps beside the video (subtitles, for example)
when its setting to import extra files is on: the file name, its kind from the extension, and the
language when Radarr names one. A movie with none shows no heading. The list is read only.

## The movie library

Every movie tile has its state with an icon and a word (Downloaded, Missing, Unmonitored, Not out yet, Downloading, Needs attention): on the grid it is a small chip on the poster, in the list and overview a line under the title. A movie with no file is not tinted red; the colour is only the small icon, the same key as before. A movie that is in the queue shows **Downloading** and its percent as it moves, even when the library was read before the download started, and it has no Search button then. With **Show search action** on, a missing movie has a Search button that asks before it searches. In the list, every row gets one more line for the percent while any movie is downloading, so the rows can grow once when a download starts and shrink when the queue is empty again.

A monitored movie that is on disk in a quality below its profile's cutoff keeps its green **Downloaded** and gains a second line in orange with an upgrade icon and the words **Below cutoff**, on the grid, list and overview tiles, in the colour key (which also counts them under **About this library**) and under the state on the page of the movie: Radarr will still take a better release. A movie with no file, one that is not monitored and one whose file reaches the cutoff show no such line; the line is what the library saved on your phone says, so it is as old as the library (see the note about a library more than a day old), and it is never guessed. The quick filter **Below cutoff** shows only these movies. In **Wanted**, **Cutoff unmet**, a movie row names the quality of its file and the one its profile wants ("Quality SDTV, cutoff Bluray-1080p"); Radarr 5.6.0.8846 does not send the quality of the file there, so such a row says only "Cutoff Bluray-1080p", and when the quality profiles cannot be read the row names no target.

An Unreleased movie tile says when the movie comes out, whatever the list is sorted by: "Digital Mon 28 Dec", "In cinemas Tue 29 Dec" or "Physical Mon 4 Jan", the earliest of the three that is not past, in your device's time and with your relative-date setting, with an icon in grey. A movie with no date known says "Date not announced"; a movie that is out says nothing extra. A series tile in the Sonarr library does the same for its next episode ("Next: Wed 30 Dec", or "No next episode known" for a continuing series with none; an ended series says nothing). The line is added to the fact of the sort, not swapped for it, wraps at large text, and has a switch **Show what is next** in **Display options** (on by default; a layout whose display options you saved earlier keeps it off until you turn it on). It is worked out from the library saved on your phone with no new request, so a library more than a day old shows its age and a date that has passed since is left out.

When a library shows data the app saved earlier, because it is being read again or the server did not answer, a small dim dot and "Read at 20:04" (with the day when it was not today) sit above the list. If the read failed, the reason is written beside a cloud icon, with a Retry button; nothing turns red and no bar covers the list. The same goes for the Sonarr, Lidarr and Readarr libraries.

The movie library sorts and filters the way Radarr's own does, see [Finding and adding titles](Finding-and-adding-titles): sort keys, quick filters, filters on genre, studio, certification, original language, movie status and collection, saved filters, and Grid, List and Overview layouts with display options and a colour key.

## A movie

The page opens with the movie's fanart across the width, darkened at the bottom: the movie's logo where Radarr has one, otherwise the title in large letters; with third-party artwork off the title stands on a plain panel and no picture is asked for. Right under it one main button chosen by the state of the movie: **Search automatically** when there is no file (the same automatic search as before), or as words with an icon and no button **Downloading**, **Available** with the quality of the file, or **Unreleased**; the state is shown once, so those three do not repeat it as a chip. Then the poster, the year, runtime, certification, rating and up to two genres. The original language, the collection and the server's name come just below the header.

The header of a movie shows only what Radarr sends: a status chip (To be announced, Announced, In cinemas or Released, with an icon and a word; tap it for what it means), the original language, the collection, the minimum availability, the tags and the alternate titles. Below it are the overview, genres, ratings, studio and release dates. Links open TMDb, IMDb, Trakt and the trailer. A movie that is out, monitored and without a file has a red **Missing** line. A movie that is in the queue has an **In the queue** card for each entry: a border in the colour of its state with an icon and a word (purple Downloading, orange Warning, red Error), the bar, the percent, how much is left, the time left, the quality and the client, and for a stuck entry the first message the server gives. **Open in queue** opens the entry. If the queue cannot be read, the card says so and offers **Retry**; it never says that nothing is downloading. A movie in no queue shows no card. The movie page also has the monitored switch, **Search automatically**, refresh and rescan, the history, the cast and crew, and the interactive search with its rejections.

A monitored movie that is Missing, or whose file is below the quality cutoff, also says when Radarr last searched for it, under the action buttons: "Last searched 3 days ago" with a search icon (tap it for the exact time), or "Never searched" in grey with a search-off icon. It uses your relative date and 24 hour choices, and nothing is asked for it. Only Radarr 7 and later tell the app that a movie was never searched for, so on Radarr 5.6 the line appears only when the server sent a time and is otherwise left out: an absent field is never read as "never". While the page reads the movie again, or when that read failed, the line adds "as last read" and the age of what is shown. A downloaded movie at its cutoff, an unmonitored one and an unreleased one show no line.

**Previous movie** and **Next movie** under the action buttons open the movie before and after this one in your library, in sort title order (the order of the library's sort by title), and are left out at the ends. They read the library the app saved on the phone and ask Radarr for nothing; until the library has been opened once on this phone they are not shown. They replace the page, so **Back** returns to where you came from.

Each cast and crew member shows a small round photo beside the name and the character or job, from the picture Radarr already sends for the person. A person without a picture shows a person icon, and so does a picture that cannot be loaded. With third-party artwork off the photos are person icons and no picture is asked for. The photos load as the list scrolls, and a screen reader reads the name and the character or job only.

**Requested in Seerr**: when the profile has a Seerr and Radarr gives the movie's TMDb number, the page reads that movie from Seerr once each time it opens (and again on refresh) and, if a request exists, says "Requested in Seerr by (name)" with the state as a word, an icon and a colour (Waiting for approval orange, Approved purple, Available green, Declined and Failed red; a 4K request says 4K). Tap it to open the title in Seerr. An account that may not see other people's requests sees only its own, and nothing is shown for a movie nobody requested. If Seerr cannot be read the page says "Seerr could not be read" in orange with **Retry**, and the rest of the page is unaffected. A movie without a TMDb number shows no line. With several Seerr services the first that knows the movie is shown, with its name. Nothing is sent to Seerr from this page.

**Edit** changes the quality profile, the minimum availability and the tags; only the fields you change are sent. There is no path or root folder field. **Delete** names the movie, its folder, the number of files and their size; **Delete files** and **Add import exclusion** start off, and cancelling sends nothing.

## Statistics

The **Statistics** row opens totals and charts for this Radarr. It reads the movie list once, and the
quality profile and tag names, and nothing else; pull down or use the refresh button to read again.

- **Totals**: movies (and how many are monitored), on disk (and the share of all movies), missing
  (monitored movies that are out and have no file, and how complete the wanted ones are), downloading
  and needs attention (the same states the library shows), not out yet
  (monitored, no file, not available yet), unmonitored (no file, not watched for) and the size on disk
  with the average size of a file. Each total is a button: Movies and Size on disk open the library of
  this Radarr, On disk, Downloading, Needs attention, Not out yet and Unmonitored open it with that
  state chosen, and Missing opens the Wanted list.
- **Movies by state** (On disk, Missing, Downloading, Needs attention, Not out yet, Unmonitored) and **by release status**
  (Announced, To be announced, In cinemas, Released, Deleted).
- The number of movies by **release status**, **quality profile**, **genre**, **studio** and **tag**,
  each as a ring chart of the eight biggest and the rest as Other, with a legend that gives each slice
  a word, a count and a percent. **Decade** (oldest first) and **file quality** (movie files by the
  quality Radarr reports for each file) are bar charts, because there are many values or the order
  matters. Movies by state keep their state colours.

Tap a slice, a bar or a legend row to open the library of this Radarr with that value chosen (for
example **Open 12 movies in Drama**). It shows as a chip you can clear and it is not saved over your
own filters. Decade, file quality, Other and an Unknown status have no library filter, so they are not
buttons. **Show as table** swaps a chart for a table of the same numbers. State is always a word and
an icon as well as a colour. Size by root
folder is not drawn: the movie list gives each movie its folder, but the app does not read it.

## Server commands

The **Server commands** row, the sync button in the movie library toolbar and the sync button of the calendar list three commands that run on the server, not on the phone, and go on
if you close the screen. Each asks first and says what it costs.

- **Update all** refreshes every movie from its metadata source and scans each movie folder. It can
  take minutes or longer on a large library.
- **RSS sync** asks every indexer for its newest releases and grabs any that match a wanted movie.
- **Search all missing** searches the indexers for every missing monitored movie. The question says how
  many movies that is, and that this can queue hundreds of searches, take hours and use up the daily
  search and grab limits of your indexers. With no missing monitored movie it asks nothing and says so.

A command the server already runs cannot be started again, whoever started it: the row says Queued or
Running until the server is done, then Done or Failed with the server's message. A command is sent
once and never repeated; if the answer is lost the row says the outcome is not known and what the server
runs is read again. A refresh of a single movie, started from the movie page, also holds Update all
while it runs.

## Status

The **Status** row opens what Radarr shows under System > Status, read only. Nothing here changes the
server: there is no Test, Restart, Shut down, Update, Backup or Run now.

- **Health**: every problem Radarr reports, worst first (Error, Warning, Notice), each with its icon,
  its level as a word, the sentence and the check it came from. The open button leads to the Servarr
  wiki page for that check, and only when the link is a web page.
- **Disk space**: each disk with what is free of the total and a bar. More than 80% used is a warning
  and more than 90% used is a danger.
- **Root folders**: each folder Radarr stores movies in, whether it is accessible, its free space and
  how many unmapped folders it holds.
- **Running now**: what the server is working on or has queued.
- **About**: version, branch, build time, package, runtime, operating system, database, app data and
  startup folders, URL base, mode, when it started and for how long it has been running.

Each block reads on its own: if one cannot be read it says so and offers **Retry**, and the others
stay. Pull down, or use the refresh button, to read all five again.

Under **More about this server** are three more read-only pages, the same as for Sonarr, see
[The Sonarr page](The-Sonarr-page): **Scheduled tasks**, **Updates** (Update available only when the
latest version is one Radarr can install) and **Events** (warnings and errors by default, 50 at a
time, up to 500).

These pages are reached from the **Status** row among the shortcuts below the dashboard.

## The file of a movie

The **File** section of a movie is a card. It shows the quality and, in words with an icon and a colour, whether the file reaches the cutoff of the quality profile (**Cutoff met**) or is below it and an upgrade is wanted. Below it are the size, languages, video, audio and audio languages, subtitles, run time, release group, scene name, custom formats with their score, when the file was added, its name and its path. A detail the server does not report is not shown. The path is shown only to read: the app never edits a path and never moves a file.

**File history** opens the history of the movie. **Change quality, language or release group** opens a form: choose a quality, type a release group (leave it empty to keep it) and, with **Change languages**, tick the languages the file should have. Nothing is sent until you tick or type something, and a language change needs at least one language. **Review changes** then asks you to confirm, naming the file and what will be set; only what the server records about the file changes, and the file on disk is not touched, moved or renamed. One request sets the change and the app reads the file again. If the answer is lost, the app does not send it again: it reads the file so that you can see what the server holds. If the file listed by the server is no longer the one you confirmed, nothing is sent. **Delete file** asks first and names the file.

## Rename files

Renaming is offered only when **Rename Movies** is on in Radarr's naming settings. When it is off,
Radarr would keep the file names but still move files out of subfolders into the movie folder, so the
app reads the setting first, lists nothing, sends nothing and says why. It does the same when the
setting cannot be read. The setting is read again just before every rename, and the app never changes
it. With the setting on, a rename can move a file from a subfolder into the movie folder.

**More**, then **Rename files** (in the menu of a movie) asks the server which of the movie's files it would rename to match its naming settings, and lists them: the current name and the name the server would give it, with the part that changes marked (struck through in the old name, bold and underlined in the new one, each with a colour). Every file is ticked; untick the ones to leave alone, or use **Select all** and **Clear selection**. When nothing differs the screen says "Nothing to rename".

**Rename N files** asks you to confirm: the server renames the files on its own disk to match its naming settings, may move them from a subfolder into the movie folder, and the app cannot undo it. Before anything is sent the app reads the preview again; if the server now lists other names, nothing is renamed and the screen says the preview is out of date, with **Check again**. Then one request renames the ticked files and the screen follows it (waiting, renaming, done or failed, each with an icon and words) and reads the list again. If the answer to the request is lost, the app does not send it again: it reads the list again so that you can see what is left. The app never changes a movie's path and never moves files to another movie or root folder; that stays on the server.

## Import existing movies

**Import existing movies** among the shortcuts of a Radarr lists the folders of a root folder that
Radarr has no movie for. It works like [Import existing series](The-Sonarr-page) on the Sonarr page,
with a movie in place of a series. Only folders the server itself reports are listed, and the app
never browses the file system or types a path. Choose the root folder in **Options for every movie
you add**, with the monitoring, minimum availability, quality profile and tags that every new movie
gets. **Search for it now** is off here whatever you chose when adding one title.

Each folder is looked up by its name, with its year if it has one, and shows the best match with its
poster and one state, always a word with an icon and a colour: **Matched**, **Check this match**,
**No match**, **Already in library**, **Could not look up**, then **Adding**, **Added** or **Not
added** with the reason. A folder is **Matched** only when the title is the folder name and no other
movie of that name competes: when two movies share the name and the folder has no year to tell them
apart, it is **Check this match**: its checkbox stays off until you choose a result with **Change
match**. **Change match** opens a search for
another name, or `tmdb:` and a number. A movie chosen for two folders is added once.

**Add 3 movies** asks first, names the count and the service, and says that nothing is moved, copied
or renamed: each movie is added pointing at the folder it was found in. Each result is listed. A
result that the server never confirmed is read again from its list of unmapped folders: a folder
that has left it is shown as **Not listed any more** (it may have been added, check the library),
counted apart from the added ones and never sent again. **Retry** adds again only those that were not added, and
nothing is ever sent again by itself.

## Import lists

**Import lists** among the shortcuts shows the lists you set up in Radarr (TMDb, Trakt, Plex, Simkl,
StevenLu, custom and the others), read only, one row each. A row says in words, with an icon and a
colour, whether the list **Adds automatically**, **Does not add automatically** or is **Disabled**, and
gives its name, what kind of list it is, what Radarr monitors for the movies it adds (Movie only, Movie
and collection or None), whether it searches when a movie is added, its quality profile and the root
folder it adds to. The app reads nothing else of a list: no address, token or other setting, and no
exclusions. Radarr does not report when a list last synced, so the page shows no sync time. Lists are
changed in Radarr; there is no way here to add, edit, delete or sync one.

## Selecting several movies

Long press a movie in the library to start selecting; tap more movies to add them. The bar offers
**Edit**, **Search**, **Monitoring**, **Rename files** and **Delete**.

- **Monitoring** offers Monitored and Not monitored, in words, and asks first.
- **Rename files** asks first and says that Radarr renames the files of the selected movies on its own
  disk to match its naming settings, may move them between folders of the same movie, and that the app
  cannot undo it. Radarr does the work in the background. A Radarr with renaming off, or whose naming settings cannot be read, is named with the
  reason and gets nothing.
- **Delete** shows how many movies, how many files and how much space they use. **Delete files** and
  **Add import exclusion** start off. With Delete files on, the page says plainly that the files and
  their folders are removed from the server for good. The button stays off until you tick that you
  understand.

Each action is sent once. If the answer is lost, the page says the movies may not have been changed and
reads the library again; nothing is sent a second time by itself. Movies that were refused stay
selected. There is no root folder or path control.
