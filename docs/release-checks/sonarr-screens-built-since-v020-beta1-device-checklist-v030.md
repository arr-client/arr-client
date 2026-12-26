## Sonarr screens built since v0.2.0-beta.1: device checklist (v0.3.0-beta.1)

**Nobody has run this list.** Every box is unchecked and no result is recorded. The screens below
were built and tested at widget level (200% text, light, dark and true black, at 320 dp and 412 dp)
and, for some, against recorded fixtures of Sonarr 4.0.0.748, 4.0.20.3014 and 5.0.0.3041. None of
them has been run on a release build against a real Sonarr, on a phone or with TalkBack. Round 7
above covers the screens of v0.2.0-beta.1 only.

How to run it: a release build of the commit that is tagged, a Sonarr 4.0.20 (and, for the rows
that say so, 4.0.0.748 and 5.0.0.3041) with a few series of mixed state (a continuing show with
a missing episode, an ended show with every file, an anime, a daily show, one with specials, one
unmonitored, one with an episode in the queue) and a root folder with an unmapped folder. Each entry
gives the steps and what should happen. **Light, dark and true black** means: repeat the look in the
three themes (Settings, Theme). **TalkBack** means: swipe through the screen with TalkBack on, and
check that each control has a name, a role and its state, that the reading order follows the screen
and that the focus lands somewhere sensible when a sheet or dialog closes. **200%** means Android's
font size at the largest setting and the display size at the default: nothing is cut off or overlaps,
and every control can still be reached by scrolling. State must always be a word and an icon as well
as a colour. Write the date, device, Android version, Sonarr version and the commit beside a box
when you tick it; leave the box empty if you did not run the step.

Do not read a box here as a result. A step that fails is a new issue, not an edit of this list.

### Calendar, month and week

- [ ] **Month.** Open the calendar, tap **Month**. Expect: a grid of the month that starts on the day
  chosen in Settings; each day with releases shows status markers (icon, colour, count); a summary
  and a chart of releases by day; tapping a day lists its episodes below; **Go to today** and the
  arrows change month. Light, dark and true black: [ ], [ ], [ ]. TalkBack reads each day as its date
  and counts in words: [ ]. 200%: [ ].
- [ ] **Week.** Tap **Week**. Expect: a grid with a row for each show and a column for each day; today
  tinted; **Previous week**, **Next week** and **Go to today** work; a cell opens its episode; with
  **Collapse episodes of one show** on (Calendar options), a cell of several episodes opens the
  series; a daily show is one wide cell, "Daily, 5 episodes", that opens into a cell for each day and
  closes again. Themes: [ ], [ ], [ ]. TalkBack names the show, day, status and markers of a cell: [ ].
  200%: [ ].
- [ ] **Options and legend.** Open **Calendar options**: turn on Show unmonitored episodes, Premieres
  only, a tag; **Reset**. Expect each to change the grid at once and to be kept after leaving and
  coming back. **Legend** lists the six statuses and the markers. The remembered view (Agenda, Month,
  Week, Downloaded) is the one last used, after the app is closed and opened. TalkBack: [ ]. 200%: [ ].

### Sonarr page and dashboard

- [ ] **Dashboard.** Open Sonarr from the services strip at the bottom of Home (Home has no tiles since discovery-first slice 6). Expect: now and next cards, downloading now, new
  for you, this week (counts, sentence and a pair of bars for each day), and the shortcuts. Pull down
  to read again. Switch off the network: the part that fails says so and offers **Retry**, the others
  stay. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

- [ ] **Missing shelf.** With a Sonarr that has aired episodes it does not have, open its page.
  Expect a Missing block after Downloading now with up to 8 red cards (series picture, series,
  SxEy, age, the word Missing), the total, and **See all missing** opening Wanted. Tap **Search**
  under a card: expect a message that Sonarr accepted a search for that episode and the button to
  read Searching meanwhile. Turn third-party artwork off in Settings: expect placeholders. With
  nothing missing the block is not there. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Library

- [ ] **Sort and quick filters.** In Series, open the sort menu: every Sonarr key (title, monitored
  status, network, quality profile, next airing, previous airing, date added, seasons, episode
  progress, episode count, latest season, path, size on disk, rating, tags, year), both directions.
  Expect each poster to show the fact of the key, and series with no value last in both directions.
  Chips All, Monitored, Unmonitored, Continuing, Ended, Missing narrow the list one at a time.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **What is next on a series tile (#811).** In Series, sorted by title, a continuing series with a known
  next episode says "Next: " and its day (or Tomorrow with relative dates on), a continuing series with none
  known says "No next episode known", and an ended series says nothing extra; sort by Next airing and the
  sort fact keeps its own line above it. In **Display options** the switch **Show what is next** is on,
  and turning it off removes the line in Grid, List and Overview. Artwork off shows placeholders. Themes:
  [ ], [ ], [ ]. TalkBack: [ ] (the tile reads the whole date). 200%: [ ] (the line wraps). 300%: [ ].
- [ ] **Filters sheet.** Open **Filters**: network, genre, series type, original language, series
  status, state, monitoring, quality profile, tags. Expect counts on each choice, chips under the
  quick chips, a cross that removes one filter, **Clear filters** when nothing matches, and the filters
  kept after leaving. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Overview and display options.** **Layout**, then Grid, List and Overview. In each, **Display
  options**: poster size, the switches, the detailed progress bar, **Use the defaults**. Expect each
  view to keep its own choices and a series with no network or tags to leave that fact out. The
  search button of an overview card asks first. **Colour key** opens the legend and the library
  summary; the progress bar on a poster reads, for TalkBack, as a percentage with the episode counts.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Fast scroll.** With 30 or more series, drag the handle at the end edge of the grid, list and
  overview, with two or three sort keys (title, year, size). Expect a bubble that follows the sort
  and the library to stop at the first title of the group when you let go; a tap on the handle opens
  the list of groups. TalkBack: the handle reads "Jump to letter" and the increase and decrease
  actions step through the groups. Themes: [ ], [ ], [ ]. 200%: [ ].
- [ ] **Bulk edit.** Select two series in the library, **Edit**: set Monitor new seasons, Series type
  and Use season folders, leaving the rest at **No change**. Expect the confirmation to name the count
  and each change and to say that nothing on disk changes; afterwards Sonarr shows the new values and
  the path of every series is unchanged. Then try to select a series and a movie together and note what the app does: the library keeps a
  selection to one service (see docs/decisions/ and
  [#343](https://github.com/arr-client/arr-client/pull/343)). Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Bulk Monitoring (Season pass).** Select two series, **Monitoring**. Expect the eleven options
  (All episodes, Future episodes, Missing episodes, Existing episodes, Recent episodes, Pilot
  episode, First season, Last season, Monitor specials, Unmonitor specials, None), each with its description, and a confirmation naming the count and the
  option. Choose one that differs from the current state (for example Pilot episode): Sonarr shows the
  episodes monitored as the option says and no path or file changes. With two Sonarr services
  selected, the request goes once to each. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Bulk Rename files.** Select series whose files do not match the naming format, **Rename
  files**. Expect a confirmation that says the server renames files on its own disk in the
  background and the app cannot undo it; nothing is sent before you confirm; afterwards Sonarr has
  renamed the files. Cancel once and check nothing changed. Use a library you can lose. Themes: [ ],
  [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Bulk Delete.** Select two series you can lose, **Delete**. Expect the count of series, of
  episode files and the size; **Delete files** and **Add import list exclusion** off; turning on
  Delete files says in words that files and folders are permanently deleted; the red button off until
  the "I understand" box is ticked, and on again only while it is ticked. Delete with files off:
  the series leave Sonarr and the folders stay. Delete with files on: the folders are gone. Check the
  exclusion list when it was on. Themes: [ ], [ ], [ ]. TalkBack reads the acknowledgement box and
  the disabled button with its reason: [ ]. 200%: [ ].

### Series, seasons, episodes

- [ ] **Series header.** Open a continuing and an ended series. Expect the status chip, the years, the
  previous and next airing (tap to switch between "in 3 days" and the date), **Links** that open the
  browser, **Alternate titles**, **More** on a long plot, **Show more details** with the path shown
  and not editable. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Previous and next series.** Open the library once, then a series in the middle, the first and
  the last. Expect **Previous series** and **Next series** at the bottom of the page, in title order, left out
  at the ends, each opening the neighbour with Back returning to where you came from; a phone that
  never opened the library shows none. Themes: [ ], [ ], [ ]. TalkBack names the series: [ ]. 200%: [ ].
- [ ] **Season cards.** Expect a card per season with progress, state, size, a monitor switch and the
  menu (Search season asks first, Interactive search, Season history, Episodes); **Expand all** and
  **Collapse all**; with the series unmonitored the switches are off and say why. Themes: [ ], [ ],
  [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Episode rows.** Expect Sonarr's order of statuses (Downloading 42%, Grabbed, Downloaded as
  HDTV-720p, To be announced, Not monitored, Missing, Not aired yet), markers, **Cutoff not met**,
  and the optional columns of **Row details**. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Swipe actions.** On a season's episode list swipe a row towards the end of the line: the
  search is sent, as the button does; swipe the other way: monitoring changes, as the switch does;
  the buttons stay. In the wanted lists there is no swipe. TalkBack: the actions menu of a row offers
  search and monitoring (wanted rows ask before monitoring): [ ]. Themes: [ ], [ ], [ ]. 200%: [ ].
- [ ] **Episode page.** Open an episode with a file, one without and an anime. Expect the airing line,
  the monitor switch, the two search buttons, the **File** card with media info (path shown only),
  **History**, **Previous episode** and **Next episode** (left out at the ends), and **Delete file**
  asking first. A 4.0.0.748 server shows fewer lines in the card and no blank ones. Themes: [ ], [ ],
  [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Last searched on the episode page (#809).** Open a monitored episode that is Missing, on Sonarr
  5.0.0.3041 and on 4.0.20.3014: before any search the 5.0 page says "Never searched" (grey, search-off
  icon) and the 4.0 page says nothing; press **Search automatically**, wait for the command to end and
  see the line become "Last searched less than a minute ago" on 5.0 (and on 4.0 only if the server sends
  the time); tap the line for the exact time; turn the server off and pull to refresh: the line adds "as
  last read" and the age of the data. A downloaded episode at its cutoff, an unmonitored one and an
  episode that has not aired show no line; one below its cutoff shows it. Themes: [ ], [ ], [ ].
  TalkBack: [ ] (reads the line and the exact time). 200%: [ ].
- [ ] **Edit and delete a series.** **More**, **Edit series**: change Monitor new seasons and Series
  type, **Save changes**; closing with unsaved changes asks. Expect the folder shown and not
  editable. **Delete series** names the folder, the number of files and their size; **Delete files**
  and **Add import list exclusion** start off. Use a series you can lose. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Manage files.** **Manage episode files** on a series and on a season: tick two files, open
  **Change quality, language or release group**, review and confirm; Sonarr shows the new quality
  and no file on disk is renamed. **Delete selected files** names the files and asks. The info button
  of a file shows the full path. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Rename.** **More**, **Rename files** on a series with files that do not match Sonarr's naming
  format, and **Preview rename** on a season. Expect old and new names with the difference marked
  (not by colour alone), every file ticked, **Rename N files** asking first. After confirming, the
  files are renamed on the server and the screen reads the list again. Change the naming settings on
  the server between the preview and the confirmation: the app says the preview is out of date.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Wanted, Activity, History

- [ ] **Wanted.** Open **Wanted**: tabs Missing and Cutoff unmet; sort (series, air date, last
  searched, both ways) and filter (Monitored, Unmonitored), kept after leaving; "Last searched 3 days
  ago" or "Never searched" on each row; press and hold to select, then **Search selected** (asks, and
  says how many are not released or are downloading), and **Monitor selected** or **Unmonitor
  selected** on the matching filter (asks, files untouched). Themes: [ ], [ ], [ ]. TalkBack: [ ].
  200%: [ ].
- [ ] **Queue sort and filters.** Activity, Queue: sort by each key; filter by status, protocol,
  quality, language and series; **Include unknown series items**. Expect the badge on Activity to
  count entries that need attention and to match the Warning filter. Themes: [ ], [ ], [ ]. TalkBack:
  [ ]. 200%: [ ].
- [ ] **History and blocklist filters.** History chips and **Filters** (quality, language, series);
  the detail sheet of an event; the blocklist filters by series and protocol and **Remove selected**
  asking first. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Blocklist posters (#767).** More, Blocklist: each row shows its series' poster (a placeholder when the
  server sent none); **Select** keeps the poster beside the checkbox and every checkbox stays 48 dp; with
  third-party artwork off only placeholders show. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the poster is not
  read). 200%: [ ].
- [ ] **History and blocklist day headings.** Activity, History and More, Blocklist: Today, Yesterday and
  dated headings, the time alone on each row, an event around midnight under the right day, **Show
  older events** without a repeated heading, relative dates off showing full dates only. Themes: [ ],
  [ ], [ ]. TalkBack: [ ] (heading navigation). 200%: [ ].

### Add, import, discover

- [ ] **Add.** Search by name and by `tvdb:` and a number: the richer result, then **Add** with every
  option (monitoring, series type, season folders, root folder, quality profile, tags, search now).
  Expect the series on the server with those values. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Import existing series.** Put an unmapped folder in a root folder, open **Import existing
  series**, check each state (Matched, Check this match, No match, Already in library), **Change
  match** with a name and with `tvdb:` and a number, tick, **Add N series**. Expect the confirmation
  to say nothing is moved, copied or renamed and the series to point at the folder it was found in;
  then **Retry** after making one fail. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Discover shows, with and without Seerr.** With Seerr linked: the three shelves, **Add** on a
  card (opens the add page) and a tap on the card (opens Seerr). Without Seerr: the screen shows rails
  from your own library and an invitation to add Seerr (see the #898 checklist). Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Discover without Seerr, and Request.** With no Seerr in the profile the Sonarr page has no
  **Discover shows** shortcut. With one, a card has **Request** (not on a show that says
  **Requested**); it opens the Seerr request form and sends nothing itself. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Discover genres, networks and studios.** On Discover shows pick a genre chip, then a network
  chip: each opens one shelf of that genre or network above the others, the chosen chip shows a
  check mark, and picking it again closes the shelf. On Discover movies the chips are genres and
  studios. With Seerr unreachable the strip says the genres could not be loaded and **Retry** reads
  them again. Nothing is sent but reads. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Import lists.** **Import lists** on the Sonarr page lists each list with **Adds
  automatically** or **Does not add automatically**, its source, monitoring, search, series type,
  season folders and root folder; with no list it says so; nothing on it changes a list. Themes:
  [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Continuing and Ended on series tiles.** Grid, list and overview each show **Continuing**,
  **Ended**, **Upcoming** or **Deleted** under the state, and TalkBack reads "Series status". Themes:
  [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Statistics, status, system, commands, settings

- [ ] **Statistics.** Totals, activity over 7, 30 and 90 days, library composition, **Show as table**
  on each chart. Expect the numbers to agree with Sonarr's own System and library pages. Themes:
  [ ], [ ], [ ]. TalkBack reads the table row by row: [ ]. 200%: [ ].
- [ ] **Statistics: Most missing.** After the episodes chart, a card of up to ten monitored series, the
  most missing episodes first. Expect each row to show the poster (a placeholder while third-party
  artwork is off), the title, "N episodes missing" in red with the Missing icon and a bar, a tap to open
  the series, and a line under the card that counts the other series that miss episodes and the missing
  episodes of unmonitored series. The counts agree with **Missing** in the episodes chart. With the
  phone offline after a first read, the card says the figures are saved and how old they are; with every
  episode downloaded there is no card. Themes: [ ], [ ], [ ]. TalkBack reads each row as the title and
  the count and says it opens the series: [ ]. 200%: [ ].
- [ ] **Status, scheduled tasks, updates, events.** The five blocks of Status (health, disk space,
  root folders, running now, about) read on their own; **More about this server** opens Scheduled
  tasks, Updates and Events. Expect a failing block to say so and offer **Retry**, events to be
  filtered and to load 50 at a time, **Copy** on an event, and no control that changes the server.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Server commands.** **Update all**, **RSS sync**, **Search all missing**, each asking first.
  Expect the message started, already running, failed or outcome unknown; the state shown as a word
  and an icon; the button off while the command is queued or running (also when Sonarr's own web page
  started it); the same command not sent twice. Use a small library: Search all missing and Update
  all load the server. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Display preferences.** Settings, Dates and times: Relative dates off (episode row, episode
  page and series header show the full date), Time format 12 and 24 hour (episode times, calendar,
  history, events), First day of the week (month, week and the dashboard week start on it); each
  applies at once. Export, then import on a clean install: the choices are back at their defaults.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

The checks above are the widget-level and fixture-level claims of the pull requests, turned into
steps. What a person must also do, and what is still missing, is in "Sonarr: what is left for the
owner" above.
