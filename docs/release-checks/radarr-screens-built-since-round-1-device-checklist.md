## Radarr screens built since round 1: device checklist

**Nobody has run this list.** Every box is unchecked and no result is recorded. The screens below were
built after round 1 (a release build of e73e34e) and tested at widget level (200% text, light, dark and
true black, at 320 dp and 412 dp) and against recorded fixtures of Radarr 5.6.0.8846 and 7.0.3.10918.
None of them has been run on a release build against a real Radarr, on a phone or with TalkBack. What
Radarr offers and what is missing is in [radarr-parity.md](../product/radarr-parity.md).

How to run it: a release build of the commit that is tagged, a Radarr 7.0.3 and a Radarr 5.6.0.8846
with a few movies of mixed state (one downloaded, one missing and released, one not out yet, one
unmonitored, one in the queue, one whose download Radarr will not import, one in a collection, one with
a tag, one with only an in cinemas date) and a root folder with an unmapped folder. The steps and the
words for **Light, dark and true black**, **TalkBack** and **200%** are those of the Sonarr checklist
above. State must always be a word and an icon as well as a colour. Write the date, device, Android
version, Radarr version and the commit beside a box when you tick it; leave the box empty if you did not
run the step.

Do not read a box here as a result. A step that fails is a new issue, not an edit of this list.

### Radarr: what is left to run

All 40 steps below are unchecked. On a phone, with a release build of the tagged commit, a Radarr 7.0.3
and a Radarr 5.6.0.8846, the order that covers the most with the fewest steps is:

1. **Dashboard**, **Shortcuts** and **Missing shelf**, then **Needs attention** (one movie whose download Radarr will not
   import), then **Movie queue** with a download that transfers.
2. **Layouts and display options**, **Ordering**, **Quick filters and facets**, **Movies below the
   cutoff**, **Live progress and Search**.
3. **Header and facts**, **Last searched on the movie page**, **Previous and next movie**, **Movie file card**, **Rename files**.
4. **Selection** and **Selection actions**, then **Delete** on a movie you can lose.
5. **Wanted**, **Wanted dates and calendar posters**, **History and blocklist filters**, **History and
   blocklist posters**, **Calendar
   options** (on 5.6 and on 7.0.3, for the Wanted sort keys).
6. **Statistics**, **Status, scheduled tasks, updates, events**, **Server commands**.
7. **Import existing movies**, **Import lists**, **Discover movies** (with a Seerr), **Facts on a movie
   result**.
8. **Collections**, **Monitor a collection**, **Add the missing movies** (on a collection you can lose),
   **Extra files**.
9. **TalkBack** and **200%** on every step that names them, once, on the phone.

The steps that only a real server can answer, and that no widget test stands in for, are **Selection
actions**, **Rename files**, **Movie file card** (the change), **Server commands** and **Delete**.

### Radarr page and dashboard

- [ ] **Dashboard.** Open Radarr from the services strip at the bottom of Home (Home has no tiles since discovery-first slice 6). Expect, from the top: Needs attention (only when
  something needs it, with a count of server errors that opens Status), Upcoming releases (a card for
  each of in cinemas, digital and physical), Downloading now, Recently added, This week (counts, a
  sentence, a bar split by state, a pair of bars for each day), Your movies, then Missing movies and
  Downloading. A movie that is not out yet reads Unreleased, never Missing. Pull down to read again.
  Switch off the network: the part that fails says so and offers **Retry**, the others stay. Themes:
  [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Shortcuts.** Library, Calendar, History, Search and add, **Status**, **Statistics** and **Server
  commands** each open their screen; without a Seerr, a Radarr that can read import lists still offers Discover, and with a Lidarr or a Readarr as well the tab has a Movies, Music and Books choice.
- [ ] **Missing shelf.** With a Radarr that has released movies it does not have, open its page. Expect a
  Missing block after Downloading now with up to 8 red cards (portrait poster, "Title (year)", "Released"
  and the year, the word Missing), the total, and **See all missing** opening Wanted. Tap **Search** under
  a card: expect a message that Radarr accepted a search for that movie and the button to read Searching
  meanwhile. Turn third-party artwork off in Settings: expect placeholders. With nothing missing the block
  is not there. Check on 5.6.0.8846 and 7.0.3.10918. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Movie page download.** With no qBittorrent in the profile, open a movie that is downloading: an
  **In the queue** card shows a purple border, the Downloading word and icon, the bar, the percent, size
  left, time left, quality and client, and **Open in queue** opens that entry. Open a movie whose
  import is blocked and one that failed: the card is orange with a warning icon or red with an error
  icon, with the word Warning or Error and the first message the server gives. A movie in no queue shows
  no card. Switch off the network on a fresh visit: the card says the queue could not be read and offers
  **Retry**, never that nothing is downloading. Artwork off: no picture is requested. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].

### Library

- [ ] **Layouts and display options.** Grid, List and Overview; in each, the display options (year,
  runtime, rating, certification, release dates) apply at once and are kept after leaving. The colour key
  names every state. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Ordering.** The sort menu offers title, monitored status, added, year, size, rating, runtime, in
  cinemas, digital release, physical release, quality profile, tags and path; direction flips; a movie
  with no value sorts last either way; the fast scroll bubble follows the key. TalkBack: [ ].
- [ ] **Quick filters and facets.** Monitored, Downloaded, Released, Wanted, Missing; facets of genre,
  studio, certification, original language, movie status and collection; each can be removed from the
  chips and is kept after leaving. TalkBack: [ ]. 200%: [ ].
- [ ] **Movies below the cutoff (#805).** With a monitored movie on disk that Radarr says is below its quality
  cutoff: its tile in the grid, list and overview and its movie page keep the green Downloaded and add an
  orange line with an upgrade icon and the words "Below cutoff"; the **Below cutoff** quick filter shows
  only such movies, and the colour key counts them. A movie with no file, one that is not monitored and one
  at its cutoff show no line. In Wanted, **Cutoff unmet**, a row reads "Quality SDTV, cutoff Bluray-1080p"
  on 7.0.3 and "Cutoff Bluray-1080p" on 5.6.0.8846. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the tile says
  "Below cutoff"). 200%: [ ].
- [ ] **What is next on a movie tile (#811).** In Movies, sorted by title, an Unreleased movie says its
  next release still ahead ("Digital Mon 28 Dec", "In cinemas Tue 29 Dec" or "Physical ...": the earliest of
  the three that is not past) in the grid, list and overview, with its grey icon; one with no date says
  "Date not announced" and one whose dates are all past says nothing; a Downloaded or Missing movie says nothing extra. Sort by Digital release and the
  sort fact keeps its own line. In **Display options** the switch **Show what is next** is on, and
  turning it off removes the line. Artwork off shows placeholders. Themes: [ ], [ ], [ ]. TalkBack: [ ]
  (the tile reads the whole date). 200%: [ ] (the line wraps). 300%: [ ].
- [ ] **Last searched on the movie page (#809).** Open a monitored Missing movie, on Radarr 7.0.3 and on
  5.6.0.8846: before any search the 7.0 page says "Never searched" (grey, search-off icon) and the 5.6
  page says nothing; press **Search**, wait for the command to end and see the line become "Last
  searched less than a minute ago" on 7.0 (and on 5.6 only if the server sends the time); tap the line
  for the exact time; turn the server off and pull to refresh: the line adds "as last read" and the age
  of the data. A downloaded movie at its cutoff, an unmonitored one and an unreleased one show no line;
  one below its cutoff shows it. Themes: [ ], [ ], [ ]. TalkBack: [ ] (reads the line and the exact
  time). 200%: [ ].
- [ ] **Live progress and Search.** A movie in the queue shows a bar that moves; a Missing movie offers
  **Search** (a Downloading, Unreleased, Unmonitored or Downloaded movie does not) and asks first; one
  search is sent. Themes: [ ], [ ], [ ].
- [ ] **Selection.** Select several movies: edit monitoring, quality profile and tags; the result is on
  the server. There is no root folder or path control.
- [ ] **Selection actions.** Select two movies. **Monitoring** offers Monitored and Not monitored in
  movie words and confirms first. **Rename files** confirms, says the server renames on disk and cannot
  be undone from the app, and sends one request. **Delete** shows the count, the files and the size, has
  Delete files and the exclusion off, needs the acknowledgement, and with Delete files on the files are
  gone from the server. Nothing is sent twice; after an unknown answer the library is read again.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Movie page

- [ ] **Header and facts.** The status chip (To be announced, Announced, In cinemas, Released) with
  icon and word and its meaning on tap; original language, collection, minimum availability, tags and
  alternate titles where the server sends them; links to TMDb, IMDb, Trakt and the trailer; a red Missing
  line for a missing movie. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Previous and next movie.** Open the Library once, then a movie in the middle, the first and the
  last. Expect **Previous movie** and **Next movie** under the action buttons, in sort title order, left
  out at the ends, each opening the neighbour with Back returning to where you came from; a phone that
  never opened the library shows none. Themes: [ ], [ ], [ ]. TalkBack names the movie: [ ]. 200%: [ ].
- [ ] **Delete.** The dialog names the movie, its folder, the file count and the size; files and import
  exclusion are off until chosen; cancelling sends nothing; the movie leaves the library.
- [ ] **Cast and crew photos.** Open a movie with a cast. Expect each cast and crew row to show a round
  40 dp photo beside the name and the character or job, a person icon where Radarr has no picture, and
  no new request beyond the credits. Turn third-party artwork off: person icons and no picture request.
  Scroll the cast and tap **Show all cast**: photos appear as the rows come into view. Themes: [ ], [ ],
  [ ]. TalkBack reads each row as name and character or job, with no mention of the photo: [ ]. 200%: [ ].
  300%: [ ].

### Activity, Wanted, calendar

- [ ] **Wanted.** Missing and Cutoff unmet; the sort keys (on 5.6 Added is offered and last searched is
  not; on 7.0.3 last searched is offered and Added is not); the monitored filter; **Monitor selected**;
  search one, several, all with the count. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **History and blocklist filters.** Filter by event kind (Grabbed, Imported, Download failed, File
  deleted, File renamed, Download ignored), quality and language; the blocklist by protocol; the detail
  sheet of a history row names the movie and only fields the server sent. Expect paging to stay honest.
  There is no date range. TalkBack: [ ]. 200%: [ ].
- [ ] **History and blocklist posters (#767).** Activity, History: each movie event shows the movie's
  poster beside the event word and its icon in the state colour (Download failed in the error colour);
  a movie the server sent no picture for keeps its event icon. More, Blocklist: each row shows its movie's poster (a placeholder when the server sent none); **Select**
  keeps the poster beside the checkbox and every checkbox stays 48 dp. Switch third-party artwork off:
  placeholders only, and the server log shows no picture request. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the
  poster is not read). 200%: [ ].
- [ ] **Needs attention.** A download Radarr will not import (import blocked, failed, stalled client)
  reads Needs attention on the tile, the dashboard and the Activity badge, never Downloading.
- [ ] **Movie queue.** With a Radarr download in the queue, the queue row, the Downloading block on the
  dashboard and Home show the movie's poster and title with the release name beneath; the entry's details
  say Movie and show the indexer, languages and custom format score; an entry whose movie Radarr no longer
  has keeps the release name and no poster. Tapping a download-problem notification opens that entry. Themes: [ ],
  [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Wanted dates and calendar posters.** A movie row on Wanted shows its release date; a movie on the
  calendar shows its poster (a placeholder when third-party artwork is off). Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Week guide posters.** Each row of the week guide starts with the poster of its show, movie, artist or
  book, above the title (initials when there is none or third-party artwork is off); the daily-show row still
  expands from its 48 dp header. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Calendar options.** **Show unmonitored** and a tag filter change the grid at once and are kept;
  a movie with three dates is on three days. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Statistics, status, commands

- [ ] **Statistics.** Totals, movies by state and by release status, profile, decade, genre, studio, tag
  and file quality, **Show as table** on each chart. Expect the numbers to agree with Radarr's own
  library page. Themes: [ ], [ ], [ ]. TalkBack reads the table row by row: [ ]. 200%: [ ].
- [ ] **Status, scheduled tasks, updates, events.** The five blocks of Status read on their own; **More
  about this server** opens Scheduled tasks, Updates and Events; a failing block says so and offers
  **Retry**; no control changes the server. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Server commands.** **Update all**, **RSS sync** and **Search all missing**, each asking first;
  the message started, already running, failed or outcome unknown; the button off while the command is
  queued or running; the same command not sent twice. The same three are offered by the sync button
  of the movie library and of the calendar. Use a small library. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].

### Import existing

- [ ] **Import existing movies.** Open it from the Radarr
  page: the unmapped folders of the root folder are listed, each matched by name; choose, change a match,
  add. Expect each movie to be added where its folder is, nothing to be moved, no field to type a path.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

- [ ] **Import lists.** Open **Import lists** among the shortcuts. Expect one read-only row for each list
  Radarr has: name, kind, Adds automatically, Does not add automatically or Disabled (word, icon and
  colour), monitoring, quality profile and root folder; no address, token or setting is shown and nothing
  can be changed. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Rename

- [ ] **Rename files.** On a movie whose file name differs from the server's naming settings, open
  **More**, then **Rename files**. Expect the current and the new name of each file, a confirmation, the
  files renamed on the server, and the preview read again before anything is sent. A movie with nothing
  to rename says so. Nothing is moved to another folder. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Movie file card

- [ ] **Movie file card.** Open a movie that has a file. Expect its quality, a cutoff line (Cutoff met or
  Below cutoff, each with an icon and a word), size, languages, video and audio, release group, scene name,
  custom formats with their score and the date added; **File history** opens the history of the movie.
  **Change quality, language or release group** opens a form, then a confirmation that names the file and
  says nothing on disk is touched, moved or renamed; after it the card shows the new values. There is no
  field for a path. **Delete file** asks first. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Discover

- [ ] **Discover movies.** With a Seerr linked to the profile, open Discover from the Radarr page.
  Expect shelves of trending, upcoming and recommended movies, a card with Request and Add, and a movie
  already in the library marked as such. Without a Seerr, a Radarr that can read import lists offers Discover with only the From your import lists row, and a profile with none offers no Discover. With a Lidarr or a Readarr in the same profile, a Movies, Music and Books choice of chips (the chosen one with a check, wrapping onto more lines at large text) shows one set of rails at a time, opening on Movies. Themes: [ ], [ ],
  [ ]. TalkBack: [ ]. 200%: [ ].

### Search and add

- [ ] **Facts on a movie result.** Search for a movie by name. Each result shows its year and studio, its
  runtime, certification and genres, a release status chip (To be announced, Announced, In cinemas or
  Released: icon, word and colour) and one rating with the site that gave it (IMDb, else TMDb, else the
  first the server sent); a result already in the library says where. A field the server did not send
  is left out, not shown as zero. Themes: [ ], [ ], [ ]. TalkBack reads the title, then the facts, then
  the library: [ ]. 200%: [ ].

### Collections and extra files

- [ ] **Collections.** Add two or more movies of one collection (for example two of a film series) and
  open **Collections** among the shortcuts of the Radarr page. Expect a card for the collection with its
  poster (or a placeholder when third-party artwork is off), "2 of 5 movies in the library", a "3 missing"
  chip (icon, word and colour), Monitored or Not monitored with an icon, and the list of its movies, each
  with In the library or Not in the library. Themes: [ ], [ ], [ ]. TalkBack reads each card as one block:
  [ ]. 200%: [ ].
- [ ] **Open a movie of a collection.** In the list of a collection, tap a movie that is In the library.
  Expect its movie page. A movie that is Not in the library or On the exclusion list has no chevron and
  does nothing. Delete that movie in Radarr, reopen **Collections** without refreshing and tap it: expect
  "This movie is not in the library any more." and the screen unchanged. Themes: [ ], [ ], [ ]. TalkBack
  reads it as a button with "Opens the movie page": [ ]. 200%: [ ].
- [ ] **The collection on a movie page.** Open the page of a movie that belongs to a collection with at
  least one movie you lack. Expect a **Collection** section with the collection name and a strip of
  posters: each with title, year and a state chip with icon and word (**Downloaded** green,
  **Downloading** purple, **Missing** red, **Unreleased**, **On the exclusion list**), the movie of the
  page marked **This movie**, and **Open collection**. Tap a movie you have: its page opens. A movie you
  lack says **Not in your library** and does nothing. In a collection of more than 40 movies the movie
  of the page is in the strip even when it is listed after the 40th. A library last refreshed more than a
  day ago shows **In your library** on its movies, with a line saying so. Stop the server and refresh: the strip stays with
  its age, the reason and **Retry**; the rest of the page stays. Turn third-party artwork off: placeholders
  and no picture request. Themes: [ ], [ ], [ ]. TalkBack reads each poster as one stop with title, year,
  state and whether it opens: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Monitor a collection.** Turn the switch on and off. Expect one change in Radarr each time and the
  card to show what Radarr now holds; refused or lost answers say so and the switch shows the server's
  state after a re-read. Nothing is added by monitoring alone. Themes: [ ], [ ], [ ]. TalkBack: [ ].
  200%: [ ].
- [ ] **Add the missing movies.** On a monitored collection, **Add N missing movies** asks first, names the
  count and the collection, and says whether Radarr will search. Confirm: Radarr adds them to its
  library with the collection's profile and root folder; the app says how many arrived after reading
  again. A second tap while it runs sends nothing. On a collection that is not monitored the button is
  absent and a line says to monitor it. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Extra files.** On a movie with subtitle files beside its video (Radarr's setting to import extra
  files on), the movie page lists them under **Extra files** with the file name, its kind from the
  extension and the language when Radarr names one; a movie with none shows no heading; a refused read says
  so with **Retry extra files**. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
