# Music and books

Add Lidarr for music, and Readarr (or Bookshelf, added as Readarr) for books, as in
[Getting started](Getting-started). Readarr is retired by its authors; see
[supported versions](https://github.com/arr-client/arr-client/blob/main/docs/user/supported-versions.md).

How far each has been checked: Lidarr 2.0.7.3849 and 3.1.6.5079 were checked against real servers in three
rounds. The first two ran the app's requests, and the second also looked at most screens once on an emulator
(no phone, no TalkBack). The third, on 2026-12-10, ran the requests of the whole of Lidarr as it is on `main`
against both versions: connecting and its failures, the library, artists and albums, search and add with every
monitor option, importing an existing folder, monitoring and editing, interactive search and grab, the queue,
history, a manual import, Wanted, the calendar, rename, retag, edition and quality, deletes and the status
reads. **No screen was opened in that round**, and no real indexer or download over a network was used. The
record and what was not run are in the
[release checks](https://github.com/arr-client/arr-client/blob/main/docs/release-checks/lidarr-against-real-servers.md#lidarr-against-real-servers).
Of the 2.0 line only 2.0.7.3849 was run, so the minimum is Lidarr 2.0.7 and the app refuses 2.0.0 to 2.0.6.
Lidarr 2.0.7.3849 could not sign in to qBittorrent 5.3.1 (4.4.5 worked). One finding stands: a manual import over files whose names are already taken in the
artist folder deleted the old files and imported nothing on 2.0.7 and on 3.1.6.5079; the app warns before sending and
reports afterwards but does not prevent it
([#593](https://github.com/arr-client/arr-client/issues/593), closed by that warning). Before v0.9.0-beta.1, after the monitor option None a later option
left the artist unmonitored; that is fixed in that release ([#594](https://github.com/arr-client/arr-client/issues/594)). The device
checklist, with every box empty, is in the
[release checks](https://github.com/arr-client/arr-client/blob/main/docs/release-checks/lidarr-screens-device-checklist.md#lidarr-screens-device-checklist).
For Readarr and Bookshelf, only what the servers do with an added author or book, an edition change, a file
quality, a rename, a retag, a manual import, unmatched files, the wanted lists, history, blocklist and
import lists was checked, on throwaway servers with requests of the app's shape; no screen was tried
against one.

## Music (Lidarr)

- **Home**: the services strip at the bottom has an item for a Lidarr or Readarr service, quiet, with "Not reachable" or "Sign in again" when that is so; Home has no tiles or counts. Downloads that need a look are the chip on Activity (see [The queue and downloads](Queue-and-downloads)).
- **Library** has a **Music** tab with one tile for each artist: its state (Downloaded, Partly
  downloaded, Missing, Unmonitored, Unreleased, Downloading), each with an icon and a word as well as a
  colour, whether the artist is Continuing or Ended, and a progress bar with the tracks you have of the
  tracks wanted (for example 34 of 40). The Overview also shows the number of albums; **Display options**
  turns each of these on or off. The library sorts by name, monitored status, quality profile, metadata
  profile, last album, next album, date added, albums, tracks, track progress, size on disk, path and
  tags (an empty value last), has quick filters for Monitored, Missing, Continuing and Ended, and
  filters by artist type, genre, metadata profile, quality profile and tag. With more than one server, the
  profiles and tags are listed under each server.
- **An artist** opens on its fanart across the top with the name over the lower part (a dark panel with the name in type when there is no picture or third-party artwork is off), one line with its type, genres and the year of the latest album, the size on disk and the rating, and one main action: the button **Search for missing albums** (it asks first) while albums are missing, the words "Downloading N albums" while any download runs, or "Up to date" with a green check when every album has its files. When the page shows a saved copy the words say "as last read" and the button is off. The discography comes next, grouped into albums, EPs, singles, broadcasts and other releases (newest
  first). Below it are the monitored switch, **Search automatically** (when the button above is not shown) and **Interactive
  search**, the overview (three lines, **More** for the rest), a bar and "N of M tracks on disk" (green when every track has a file, orange otherwise, left out when there are no tracks), its type, status, genres, rating, next and last album (what the server does not
  send is left out), the quality profile, metadata profile, tags and path, a button for each link to
  another site (more than six are behind **Show N links**, N being how many there are; links of one name also say their site), and the history of the artist. **Previous artist** and **Next artist** at the end of the page open the artist before and after this one in your library, in sort name order (the order of the library's sort by name), and are left out at the ends. They read the library the app saved on the phone and ask the server for nothing; until the Music tab has been opened once on this phone they are not shown. They replace the page, so **Back** returns to where you came from. The albums are shown as a wall of large covers; the **List** button above the first group (and **Covers** to go back) shows rows instead, in the same groups, and the app remembers the choice: each cover has a small round badge in its corner with the state as an icon in its colour (the word shows when you press and hold the badge, and is written under the cover at 130% text and above), the title and the year, and a thin bar of the tracks you have on a partly downloaded album; tapping it opens the album, and pressing and holding the cover anywhere but on the badge, or the three-dot button on the cover, has the monitored switch and the search (a screen reader offers the same as an action on the cover). Chips above the discography filter it to **All**, **Missing**, **Monitored** or **Unmonitored**, each with how many albums it holds ("Missing 4"); Missing is the albums that are released, monitored and not all on disk, and its chip is red with an icon and the word when selected. It also lists albums that are partly downloaded or downloading (their rows are orange or purple, not red), so it can count more than the server's Wanted list for that artist. A group with no matching album is left out, a line says "N of M albums" while a filter is on, and the filter applies to the rows and to the covers alike. When nothing matches, the page says "No missing albums" (or the same for the other two) with a **Show all** button; if the albums are saved ones that could not be read again, it says they may be out of date instead. The filter belongs to the artist you are on and is not kept after you close the app. Each album in the discography shows its secondary types (Live,
  Compilation and so on), its release date, the tracks you have of the tracks wanted, and its state; its
  own switch monitors that album, and its search button asks first and then searches for that album. The three-dot **More actions** button has **Edit artist**, **Refresh
  metadata**, **Rescan files**, **Preview rename**, **Preview retag** and **Delete artist**.
- **An album** opens with a large square cover (about 60% of the width, at most 320 dp) over a faint blurred copy
  of itself, then its title, type and year, its artist as a button, and one action by state: **Search for it**
  while it is missing (it sends the album search and says the server took it; it is off while the page shows
  saved data), a quiet "Downloading" line, "Downloaded, FLAC" with a check (the quality only when every file
  has it), or "Comes out Mar 5", each with an icon and a word. The tracks come next, by disc, as a numbered list
  with the length and a small state icon (a screen reader says the state in words); tap a track that has a file
  to open its card (quality, size, **Change quality**, delete) and tap again to close it. Below them are the
  files ("N of M tracks on disk" with a bar and the quality upgrade line), the monitored switch, **Search automatically** (for every album, whatever
  its state) and **Interactive search**, the overview, the genres, rating, total length, size, the edition in use, a button for each link to
  another site (what the server does not send is left out), and its history. With third-party artwork off the
  cover is a plain placeholder and the app asks for no picture.
- **Below the quality cutoff.** When at least one track file of the album is below the quality cutoff,
  an orange line with an upgrade icon under the state line says "3 of 12 files below the quality cutoff"
  (the files the page already read, no new request), with **Search for upgrades**, which starts the same
  album search as **Search automatically** and says that it was accepted. The green Downloaded stays. An
  album whose files all reach the cutoff shows no line, and neither does one whose tracks are still
  loading or could not be read: the app never says that files are at the cutoff when it has not read them.
  A book page does the same for its files ("1 file below the quality cutoff"). The same albums and books
  are listed under **Cutoff unmet** in [Wanted](Wanted).
- **A track's file** has its own card: whether the quality cutoff is met (an icon and words), the quality,
  audio codec, bit rate, sample rate, bit depth, channels, size, date added, release group and scene name
  when Lidarr sends them, and the path. **Change quality** records another quality for the file; it asks
  first, naming the file, and changes nothing on disk. **Delete file** asks first and deletes that file on
  the server; the track stays in the library.
- **Change edition** chooses another edition (release) of the album from those Lidarr lists. It asks first,
  because Lidarr then matches the album's files again: the files are not moved, but one that does not match
  the new edition is no longer linked to a track, and the track shows as missing (a monitored album may be
  downloaded again). A quality you set by hand is lost. **Let Lidarr switch editions** is off to start
  with, so your choice stays; with it on, Lidarr may switch back at once.
- **Monitoring.** The monitored switches of an artist and of an album change that one thing. A monitor
  option (All albums, Future albums, Missing albums, Existing albums, First album, Latest album, None) is
  chosen when an artist is added and can be applied again to an artist afterwards. Lidarr's None also
  unmonitors the artist itself, so any other option applied afterwards also monitors the artist again; the edit
  sheet says so under the chosen option when the artist is unmonitored. The same holds for a selection of
  artists: any option but None also monitors the unmonitored artists in it, and the sheet and the confirmation say
  "also monitors N unmonitored artists" before you apply (from v0.9.0-beta.1).
- **While Lidarr is still doing the first scan of an artist**, the scan may undo changes, so for that artist
  and its albums the app sends no monitoring change (the switches, a monitor option, a wanted list), no
  **Edit artist**, no **Change edition**, and no monitoring, quality profile or tag change from a selection.
  It says so and asks you to try again afterwards. A selection with one such artist gets none of those edits
  on that server. **Delete**, renaming files (of a selection too), **Delete file**, **Change quality** and the
  rename and retag previews are still sent. The app waits for the first scan only: a change made while a later
  **Refresh metadata** runs is sent, and Lidarr may undo it when the refresh ends.
- **Edit artist** changes the quality profile, the metadata profile, the tags and **Monitor new albums**
  (all new albums, no new albums, or only newer albums); only the fields you change are sent. There is no path or root folder field and nothing is moved. Take care with the metadata
  profile: Lidarr removes the albums a stricter profile does not allow, and changing it back does not
  restore them.
- The artist page says in its details whether new albums will be monitored: **New albums** reads All new
  albums, No new albums or Only newer albums. No new albums is orange with a warning icon and says new
  albums will not be monitored, so they will not reach Wanted, with an **Edit artist** button. A server that
  does not send the setting reads Not read. The saved copy shows the saved words and cannot be edited.
- When an artist or album page shows what was saved, because it is being read again or the server did not
  answer, a dim dot and "Read at 20:04" (with the day when it was not today) sit at the top, with the line
  "Showing what was saved. Changes are off until it is read again." If the read failed, the reason is written
  beside a cloud icon in the quiet text colour, with a **Retry** button. Nothing turns red and no grey strip
  covers the page. Albums, tracks or history that could not be read say so the same way ("Albums could not
  be read. Try again.") with their own Retry; whatever was read before stays.
- **Delete** an artist or an album names it; Delete files and the import list exclusion start off, and
  cancelling sends nothing.
- **Select** several artists in the library to set their monitoring (all, future, missing, existing,
  first or latest album, none), change their quality profile and tags, rename their files, delete them
  or search for them. Delete names the titles, files and size, starts with Delete files and the import
  list exclusion off, and needs a tick before it is sent. Rename asks first, saying files can move between folders of the same artist, and has no preview for a selection; one artist previews its rename from its own menu (see below).
- **Preview rename** and **Preview retag** are in the menu of an artist and of an album. Rename lists each
  file with its track, its path now and the path Lidarr would give it; Retag lists each file with the tags
  Lidarr would change (old and new value). Files that need no change are not listed, and an empty list
  says "Nothing to rename" or "Nothing to retag". Every listed file starts ticked: untick the ones to leave
  alone, then Rename or Retag. The app asks first, naming how many files (a retag says the audio files are
  rewritten), reads the preview again and sends nothing if it changed, then shows the progress and reads the
  files again. The app cannot undo a rename or a retag. You never type a path and the app moves nothing
  itself: Lidarr renames by its own naming settings.
- **A retag can erase other tags.** When Lidarr is set to remove all tags before writing its own (Scrub
  Audio Tags), every tag it does not write is erased, including comments, composers and tags of your own,
  and the preview does not list them. The app reads that setting (it never changes it) and says so in the
  confirmation, also when the setting cannot be read.
- **Renaming needs Rename Tracks on** in Lidarr's naming settings. When it is off, Lidarr would keep the
  file names but still move files out of their album folders into the artist folder, so the rename preview
  and the renaming of a selection read the setting first, send nothing and say why. They do the same when
  the setting cannot be read. The setting is read again just before every rename and is never changed by
  the app. With the setting on, a rename can move files into the album folders the naming format names.
  Retag does not depend on it.
- **Server commands** "Update all" (refreshes every artist), "RSS sync" and "Search all missing" (every
  monitored missing album, with the count) are on the service page and the library. Each asks first, shows
  its progress and outcome, and shows as running when the server already runs it.
- Search finds artists and albums to add, as in [Finding and adding titles](Finding-and-adding-titles). An
  artist is added with a root folder, a quality profile, a metadata profile, a monitor option, what to
  do with new albums, tags and **Search for it now**; an album of an artist you do not have adds the artist
  too. Adding an artist or album the service already has applies only the search choice; it keeps its own
  settings. When you add an album of a new artist, Lidarr monitors that album and the artist, and no other
  album it lists for them then, so adding an album has no monitor option. **Monitor new albums** sets what
  happens to albums Lidarr lists later: all are monitored, none, or only those released after the newest
  one. **Search
  for it now** searches for that one album: at once for an artist you have, and for a new artist after the
  artist has been scanned, when an album that is not released yet is left out. If the album is added but
  the search cannot be started, or the app cannot tell whether it was, the app says so. While Lidarr is still
  scanning an artist that was just added, another album of that artist cannot be added: the scan may stop
  monitoring it, so the app says so and sends nothing. Wait for the scan to finish, then add the album, or
  monitor it if Lidarr lists it by then. The refusal was checked against 3.1.6.5079 and 2.0.7.3849 with the
  app's own requests, not on a screen. Each result tells
  itself apart: an artist shows its type, a note that separates artists of one name, genres, status and
  rating; an album shows its artist, year, type, number of tracks, genres and rating. What the server does
  not send is left out.
- The queue, history, blocklist, wanted lists, calendar and notifications work as for movies and series.
  Wanted lists albums and sorts them by title, release date or artist, shows only monitored or only
  unmonitored albums, and monitors or unmonitors the albums you select. On Lidarr 2.6.3 and later it also
  sorts by when albums were last searched and says when each one was; an older Lidarr does not report that,
  so nothing is said about it. History filters by kind of event (including File retagged) and by
  quality; the blocklist filters by protocol. A Lidarr history row shows the square cover of its album
  beside the event word and icon (from the album the server already sends; an event whose album has no
  picture keeps its event icon, and with third-party artwork off a placeholder shows and no picture is
  asked for). The blocklist rows keep the block icon: the server sends no album with them.
- **Status** is on the service page: the version, branch, database and run time, the health problems, disk
  space, the root folders with their free space, and from it the scheduled tasks, the updates and the events
  with a level filter. It is read only; nothing is restarted, updated or backed up from the app.
- **Manual import** works for music (see [The queue and downloads](Queue-and-downloads)). Lidarr deletes
  the file each chosen track already has, with its lyrics and other extra files.
- **Import existing artists** is on the Lidarr page. It lists the folders of each root folder that are not
  an artist yet, looks each up as an artist by its name and ticks only a folder with one clear match. A
  folder with several artists of that name, or with none, is marked and is not ticked; you can change the
  match or leave it out. The choices you make once (quality profile, metadata profile, monitor option, what
  to do with new albums, tags, whether to search) apply to every artist you add. Each artist is added
  pointing at the folder it was found in. Nothing is moved, copied, renamed or deleted, and Lidarr scans
  each folder afterwards. The result says how many were added and which were not, with the reason.
- **Import lists** is on the Lidarr page and read only: each list with its source, whether it adds by
  itself, what it monitors, whether it searches and its quality and metadata profiles. They are changed in
  Lidarr.
- **The Lidarr page** is a dashboard like the Radarr page: Needs attention (stuck downloads and server
  errors), Upcoming releases with the album covers, Downloading now with live progress, Missing, Recently added,
  This week (what came out, how much is downloaded, unmonitored albums included) and Your music (artists, monitored, albums, tracks on
  disk, missing tracks and downloading), then the shortcuts. Missing is red, downloading purple,
  downloaded green and needs attention orange, each with an icon and a word.
- **Recently added** on Home and on the Lidarr page lists the albums that arrived, one tile for each, newest
  first, not only the last tracks. Lidarr records one import for every track, so the app reads its history
  page by page, at most 5 pages of 50 events one after the other, until it holds 10 albums or reaches an
  import older than 7 days. When it stops at the fifth page with fewer albums, the section says "Showing the
  latest N albums. Older albums are not shown." When a later page cannot be read, the albums already read stay,
  the section says it is partial and offers **Retry**. Pull down reads again; it is not read in the
  background. With third-party artwork off, a plain placeholder stands in for the cover.
- **Missing** on the Lidarr page lists the monitored albums that are out and not on disk, newest release
  first, up to 8 cards, with a line that says how many are missing in all and **See all missing**, which
  opens the Wanted list. Each card has the square cover (a plain placeholder when third-party artwork is
  off in Settings), "Artist - Album", the year, "N of M tracks on disk", and a red card, icon and the word
  Missing. Tap a card for the album. **Search** under a card asks Lidarr to search for that one album, as
  the search button of a Wanted row does, and says so; while it is being sent the button reads Searching
  and cannot be tapped again. An album already in the queue is not here (it is under Downloading now). The
  block is not on the page while nothing qualifies; if it cannot be read it says so with **Retry**.
- **Statistics** (from the Lidarr page) shows the totals, tracks on disk against missing tracks, **Most
  missing** (the ten monitored artists with the most missing tracks, each with its count in red with the missing
  icon and the words and a bar of how much of its music is missing; a row opens the artist, and the line under
  the card says unmonitored artists are left out and how many tracks they are missing), artists by
  quality profile, the ten artists that take the most room, artists by type and by tag, and **all albums
  by type** (album, EP, single, broadcast, other; monitored or not). Each figure except the size bars and the
  albums opens the library filtered to it, and each chart can be shown as a table. Everything but the albums is
  worked out from the artist list the library already reads. The albums card asks Lidarr once for all its albums
  when you open Statistics, and again only when you refresh or press Retry; it has its own progress bar. If the
  answer is over the 64 MiB the app accepts, the card says the library is too large to count its album types
  and offers Retry. The other figures are not affected either way. How large a library has to be to hit
  that limit is not measured on a real big library (a synthetic estimate is in the decision record)
  ([#420](https://github.com/arr-client/arr-client/issues/420)).

Lidarr 2.0.7 lists no images for the artists in its library, although it holds their posters. For an artist
with no listed image the app asks the server for its poster, and shows the placeholder when there is none
([#460](https://github.com/arr-client/arr-client/issues/460)). The artist page has no backdrop for such an artist, so it opens on the dark panel with the name in type. This was tested against recordings and the server's answers, not looked at on a
screen.

### What Lidarr in the app does not do

- It **never edits a path, moves files or changes a root folder**; renaming is Lidarr's, by its own naming
  settings, after a preview and a question.
- **No iCal address** and **no import of any folder by typing its path**; importing existing artists works from
  the folders of your root folders only.
- **Not offered**: a table view of the library, discovery of music (the discovery
  source is Seerr, which has no music), and Lidarr's settings, import list setup, exclusions, root folders and
  metadata profiles. Do those in Lidarr.
- **Read only**: import lists, and the status pages (version, health, disk space, scheduled tasks, updates and
  events).
- **Try on a library you can lose first**: deleting an artist, an album or a file, renaming, retagging, changing
  an edition (the files are matched again and one that does not match is left unlinked), changing a quality and a
  manual import (Lidarr deletes the file each chosen track already has, and on 2.0.7 and 3.1.6.5079 it deleted files and
  imported nothing when the file names were already taken, so the app warns and reports but cannot prevent it, [#593](https://github.com/arr-client/arr-client/issues/593)).

## Books (Readarr)

**What was checked.** On 2026-12-09 the app's requests (not its screens) were run against Readarr
0.4.18.2805 and Bookshelf 0.4.21.182 in containers: connecting, searching, adding, monitoring, editing,
the queue, manual import, history, Wanted, the calendar, unmatched files, retag, quality and edition, and
deleting. Rename was run with renaming turned on by hand on the server. No screen was opened on a device,
and no Calibre library was tried. Both are listed as partly verified in
[Supported versions](https://github.com/arr-client/arr-client/blob/main/docs/user/supported-versions.md).

- **Library** has a **Books** tab with two views, **Authors** and **Books**; the app remembers which one you
  used last. Both have a grid, a list and an overview, **Display options**, search, filters and saved filters,
  and show each state with an icon and a word as well as a colour.
- **Discover books** (a button on the Readarr page; Seerr is not needed, and Seerr has no books) suggests
  what to read from what your Readarr already lists, in rows that are left out when empty: **Next in your
  series** (the book after the highest one you have on disk, only where Readarr gives the order of the
  series and lists that book, with Search when it is missing or Monitor when it is not monitored),
  **New from your authors** (books released in the last 90 days that are not monitored, each with
  Monitor), **Coming soon** (listed books out in the next 90 days) and **By genre** chips that open a grid
  of the books of that genre. The series order costs one request for each author, so the row reads the 12
  authors whose books were added most recently and says so when there are more; an author whose series
  could not be read is counted with Retry. A search field at the top opens the search that adds an author
  or a book. A saved copy shows "Read at" with Retry; third-party artwork off shows plain tiles and loads
  no picture. With a Readarr service and no Seerr the same rows are the Browse tab of Discover; with Lidarr
  as well the tab has a Music and Books choice. With Seerr in the profile the tab stays the Seerr rails.
  Not checked on a device or with TalkBack.
- **Authors** show whether each author is Continuing or Ended and a progress bar with the books on disk of the
  books wanted. They sort by first or last name, monitored status, quality profile, metadata profile, next
  book, last book, date added, books, book progress, size on disk, rating, path and tags, and filter by
  Monitored, Missing, Continuing, Ended, genre, metadata profile, quality profile and tag.
- **Books** show each cover with its title, author, series and state, and open the book's page. They sort by
  title, author, release date, date added, rating and size, and filter by monitored, missing, genre and
  quality profile (that of the author).
- The **author page** shows the status, rating, genres, the next and last book and the links to web pages, with
  a wide picture above the poster when the server has one. Missing values are left out. Its books can be
  ordered **By release date** or **By series**; the series come from one request, made only when you choose
  By series, and if it fails the app says so, offers Retry series and keeps the date list. Each book shows its
  cover, release date, state, a monitor switch and a search button that asks first. The **Covers** button beside the order choice (and **List** to go back) shows the books as a shelf of portrait covers in the same order and series groups, and the app remembers the choice: each cover shows the title, the year (and the place in the series), and the state in a word, an icon and its colour; tapping it opens the book, and the three-dot button on the cover has the monitored switch and the search. Chips above the books filter them to **All**, **Missing**, **Monitored** or **Unmonitored**, each with how many books it holds ("Missing 4"); Missing is the books that are released, monitored and have no file, and its chip is red with an icon and the word when selected. A line says "N of M books" while a filter is on, and the filter applies to the rows, to the covers and to the series groups alike (a series with no matching book is left out). When nothing matches, the page says "No missing books" (or the same for the other two) with a **Show all** button; if the books are saved ones that could not be read again, it says they may be out of date instead. The filter belongs to the author you are on and is not kept after you close the app. **Previous author** and
  **Next author** under the header open the author before and after this one in your library, in sort name
  order (the order of the library's sort by name), and are left out at the ends. They read the library the
  app saved on the phone and ask the server for nothing; until the Authors tab has been opened once on this
  phone they are not shown. They replace the page, so **Back** returns to where you came from.
- The **book page** opens with a large portrait cover (about half the width, at most 200 dp) over a faint blurred
  copy of itself, then the title, the year and page count, the author as a button, and one action by state:
  **Search for it** while the book is missing (it sends the book search and says the server took it; it is off
  while the page shows saved data), a quiet "Downloading" line, "On your shelf, EPUB" with a check (the format
  only when every file has it), or "Out Mar 5", each with an icon and a word. The series strip comes right under
  it. The description follows, cut at four lines with **More**; below are the monitored switch, **Search
  automatically** (for every book, whatever its state) and **Interactive search**, the upgrade line, the
  details, the links, the files with their cards, the history and the editions. With third-party artwork off the
  cover is a plain placeholder and the app asks for no picture. The page shows the release date, rating, pages,
  genres, series, disambiguation, size on disk and links, and the
  description of the monitored edition when the book has none. Each file shows its quality with whether the
  cutoff is met, the date added, the size and the audio facts the server sends. When a file is below the
  quality cutoff an orange line under the state line says so ("1 file below the quality cutoff") with
  **Search for upgrades**, which starts the book search; it is left out while the files are not read.
- On the author and book pages a read that failed or is old is said quietly. A part that could not be read
  (the books, the series, the files, the history, the series strip) shows one muted line with a small icon and
  the reason in words, and a **Retry** button (a cloud when the server did not answer, a lock when the key was
  refused); nothing is red. A page that shows saved data keeps showing it, with a dim dot and "Read at 20:04"
  (read aloud as "Last read at 20:04"), a line saying that changes and searches wait until it is read again,
  the reason and **Retry**; the buttons that need fresh data stay off until a read works.
- A book that belongs to a series shows a **Series** section on its page: the series name, **Book N of M**
  and a strip of portrait covers in series order, each with its place, title and state in a word, an icon and
  its colour, the open book marked **This book** in its place. A missing book has a **Search** button under its
  cover that asks first and then searches for that book (left out when the saved states are over a day old or
  the page shows saved data). A tap on a book opens it; a book this
  phone has not saved shows its place and **State not read** and still opens. The series is one
  request, made when the page opens (the author's series list); the books come from what the phone saved,
  so books saved more than a day ago show no state, with a line saying so. If the request fails the
  section says why and offers **Retry**, and the rest of the page is unchanged. A series of more than 40
  books shows 39 and the open book, with how many more there are. With artwork switched off the covers show
  the position number and no picture is asked for.
- Deleting an author names its folder, the number of book files and their size.
- **Select** several authors to set their monitoring (all, future, missing, existing, first or latest book,
  none), change their quality profile, metadata profile, **Monitor new books** and tags, rename their files,
  delete them or search for them. Delete names the titles, files and size, starts with Delete files and the
  import list exclusion off, and needs a tick before it is sent. Authors are deleted one at a time: if one fails, the app says how many
  were deleted, what the server answered and how many were not sent. Renaming files follows the server's naming
  format, folders included: a format without a book folder takes files out of their book folders. While
  renaming is turned off on the server, Rename files sends nothing and says why, because the server would move
  files out of their book folders; turn renaming on in the server's own settings. If the app cannot read that
  setting, it sends nothing and says so. A new metadata profile does not change the books at once: at the next
  refresh the server can add books, and remove books without files that the profile leaves out. No path or root folder is changed. The requests were tried
  against real servers, and the screens were not.
- Search finds authors and books to add, as in [Finding and adding titles](Finding-and-adding-titles).
  Adding an author the service already has applies only the search choice; it keeps its own settings.
  A book result shows its series and position, rating out of five, a note that tells it apart, genres and
  number of pages; an author result shows that note, the rating and whether the author is Continuing or
  Ended. What the server does not send is left out. If a search finds nothing or fails, see
  [below](#when-a-book-search-finds-nothing-or-fails).
- When you add a book of an author you do not have, the author is added too. **Monitor** starts as **Only
  this book**: Readarr monitors that book and the author, and no other book it lists for them. **All books**
  monitors every book of the author. **Search for it now** searches for the one book you added. While Readarr
  is still scanning an author that was just added, another book of that author cannot be added: the scan may
  stop monitoring it, so the app says so and sends nothing. Wait for the scan to finish, then add the book,
  or monitor it if Readarr lists it by then.
- **Change edition** on a book chooses another edition from those the server lists, each with its title,
  format, language, publisher, ISBN or ASIN and pages. **Let the server switch editions** starts as the
  server has it; with it on, the server may change the edition when it imports files. The app asks first and
  says what happens to the files the book already has: Readarr leaves them on the edition they were imported
  as, Bookshelf puts every one of them on the new edition, and neither moves or rewrites a file then. For a
  server the app does not recognise it says both. While the server is still doing the first scan of the
  author, nothing is sent: the scan may change the edition back.
- **Change quality** (the button on a book's file) records another quality for the file. It asks first,
  naming the file, and changes nothing on disk.
- **Preview rename** and **Preview retag** are in the menu of an author and of a book. Rename lists each file
  with its book, its path now and the path the server would give it; Retag lists the tags it would change
  (old and new value). Every listed file starts ticked: untick the ones to leave alone. The app asks first
  (a retag rewrites the files, and may put the cover picture in them), reads the preview again and sends
  nothing if it changed, then shows the progress. The app cannot undo either. You never type a path: the
  server renames by its own naming settings. **Preview rename** works only while **Rename books** is on in
  the server's Media Management settings (it is off on a new server): with it off, a rename moves files out
  of their book folders, so the app offers and sends none. The same holds when the setting cannot be read.
  Retag does not depend on it. Retag lists audio files, and ebooks only when Calibre manages them. A file in
  a Calibre library cannot be ticked and the app sends no retag for it, because Calibre may rename or move it;
  the same holds when the app cannot check the library the file is in. When the server has tag scrubbing on, or
  the app cannot read that setting, the confirmation says all other tags in the files are erased, including
  tags the preview does not show. Calibre libraries were not tried on a server; scrubbing was off in the round that was run.
- **Monitor new books** (all new books, no new books, or only newer books) is chosen when an author or a book
  of a new author is added, and can be changed in **Edit author**. With all new books, a book Readarr lists
  for the author later is monitored even if it is an old one.
- The author page says in its details whether new books will be monitored: **New books** reads All new
  books, No new books or Only newer books. No new books is orange with a warning icon and says new books
  will not be monitored, so they will not reach Wanted, with an **Edit author** button. A server that does
  not send the setting reads Not read. The saved copy shows the saved words and cannot be edited.
- The queue, history, blocklist, wanted lists, calendar and notifications work as for movies and
  series. The queue, history, blocklist, calendar, Home and notifications name the author and book, with
  the book cover where there is one (notifications have no picture). A download the server has not matched
  to a book keeps its release name. Covers in the queue, history and the imports on Home come from the web
  address the server gives, so they are not shown with third-party artwork turned off.
- **Wanted** lists books, newest release first to start with, and sorts them by title, release date,
  author or when they were last searched, shows only monitored or only unmonitored books, and monitors or unmonitors the books you select. Each
  row gives the release date and when the book was last searched. The unmonitored list also holds the
  books of an unmonitored author: monitoring such a book does not take it off that list until the author
  is monitored.
- **History** filters by kind of event and by quality, and the **blocklist** by protocol. Readarr filters
  only the kind of event itself, so the app filters quality and protocol on the device, a page at a time:
  a page may show nothing while **Show older** still finds more. With several services in a profile, the
  quality filter matches the server's quality numbers, which services share for different qualities.
- **Import lists** is on the Readarr page and read only: each list with its source (Goodreads, Hardcover
  on Bookshelf, LazyLibrarian, another Readarr), whether it adds by itself, what it monitors, whether it
  searches, its quality and metadata profiles and its folder. They are changed in Readarr.
- A stuck, failed or blocked download reads **Needs attention** (orange) on its author and book, and a
  running one **Downloading** (purple). **Show unmonitored** on the calendar adds unmonitored books and
  the books of unmonitored authors.
- **The Readarr page** starts with two rows of covers: Recently added (books that arrived in the last 14
  days) and Coming soon (releases to come). Each cover has a small corner chip with an icon and a word for
  its state, a line under the title, and opens the book; See all opens the library or the calendar. A row
  with nothing in it is left out. When a row could not be read again it keeps what it had, with a dim dot
  and "Read at" and the reason, and Retry. With third-party artwork off the covers are plain tiles with the
  title. Below the rows come Downloading now with live progress, Missing, This week and Your books
  (authors, monitored, books, books on disk with their size, missing books), then the shortcuts. Stuck
  downloads and server errors are no longer a block on this page: they are on the Service health page in
  Settings. Missing is red, downloading purple and downloaded green, each with an icon and a word. Missing books counts the monitored authors, from the figures in the author list, so it
  may differ from the Wanted list.
- **Missing** on the Readarr page, after Downloading now, is a shelf of the books that are out, monitored and
  not on disk, newest release first, up to 8 cards. Each card has the portrait cover (a plain placeholder
  when third-party artwork is off in Settings), "Author - Book", the series when the server gives one, the
  release year, and a red card, icon and the word Missing. A line says how many are missing in all, and
  **See all missing** opens the Wanted list. Tap a card for the book. **Search** under a card asks Readarr
  to search for that one book, as the search button of a Wanted row does, and says so; while it is being
  sent the button reads Searching and cannot be tapped again. A book already in the queue or not out yet is
  not here. The block is not on the page while nothing is missing; if it cannot be read it says so with
  **Retry**.
- **Statistics** (from the Readarr page) shows the totals, books on disk against missing, **Most missing**
  (the ten monitored authors with the most missing books, biggest gap first, each with its count, a red
  bar and a row that opens the author; the counts add up to the missing books figure and the card is left
  out when nothing is missing), authors by quality profile, the ten authors that take the most room and
  authors by tag. Each figure except the size bars opens the library filtered to it, and each chart can
  be shown as a table.
- **Server commands** "Update all" (refreshes every author), "RSS sync" and "Search all missing" (every
  monitored missing book, with the count) are on the service page and the library. Each asks first, shows
  its progress and outcome, and shows as running when the server already runs it.
- **Status** is on the service page: the version, health problems, disk space, root folders, scheduled
  tasks, updates and events. It is read only; nothing is restarted, updated or backed up from the app.
- **Manual import** works for books (see [The queue and downloads](Queue-and-downloads)). Readarr deletes
  every file the chosen book already has, of any format or edition, with their extra files, and in a
  Calibre library removes the book's formats from Calibre. It deletes for good unless the server has a
  recycle bin, and may remove the whole download, files you did not choose included. Each file shows the
  **Edition** it is put on; the one you choose is used for every file of that book, and importing makes it
  the book's edition. Files on different editions of one book cannot be imported together.
- **Unmatched files** is on the Readarr page. It lists the book files the server could not match, with name,
  folder, size and quality. **Add missing authors** asks first, then has the server scan all its root folders
  and add the authors it can match, with each root folder's profiles and monitoring; when the scan ends the
  app says how many files left the list. A file can stay because the metadata source did not answer, and
  some servers do not look a file up again until it changes. If a root folder is a Calibre library, or the
  server does not say, it is only sent while the server writes no tags into existing files, because writing
  tags there can rename or move them.
- **Match** on an unmatched file chooses the author, book and edition from those in your library, asks, and
  imports the file where it is: it is not moved or renamed and no other file is deleted. The edition you
  choose becomes the monitored one of the book. A server set to write tags may write them into the file.
  If it is also set to remove all tags first, or the app cannot tell, **Match** and **Add missing authors**
  warn that your own tags in audio files are erased.
- If the app cannot confirm what an import did, it says so and locks **Match** and **Delete file** for that
  file until the app is restarted. Check the server.
- **Delete file** on an unmatched file asks first, naming it. The server deletes it, or moves it to its
  recycle bin if one is set.
- A file in a Calibre library, or outside every root folder, can be neither matched nor deleted here.

### When a book search finds nothing or fails

Readarr does not hold a catalogue of books. To search and to add, your server asks a **metadata source**, a
web service about books and authors. Your library, queue, history and calendar come from the server's own
database and do not need it.

- Readarr was retired by its authors in June 2025. Their
  [announcement](https://github.com/Readarr/Readarr#readme) says the project's metadata "has become
  unusable", that they will not repair it, and that third-party mirrors exist, which they do not support. The
  one they name is [rreading-glasses](https://github.com/blampe/rreading-glasses).
- A stock Readarr asks `https://api.bookinfo.club/v1/`
  ([source](https://github.com/Readarr/Readarr/blob/0b79d300/src/NzbDrone.Common/Cloud/ReadarrCloudRequestBuilder.cs))
  unless another address is set on the server, on the Development settings page, which the menu does not
  list ([source](https://github.com/Readarr/Readarr/blob/0b79d300/src/NzbDrone.Core/MetadataSource/MetadataRequestBuilder.cs)).
  A search by name often answers with nothing, not with an error, when the source fails.
- [Bookshelf](https://github.com/pennydreadful/bookshelf), a fork of Readarr that you add as Readarr, takes
  the address from `METADATA_URL`, by default `https://api.bookinfo.pro`
  ([source](https://github.com/pennydreadful/bookshelf/blob/3ac41f7e/docker/Dockerfile)). It sends the search
  by name there too and reports a failure of it as an error.

So the app says, after an empty answer, that it can mean the metadata source is not working, and after an
error the server reports for a search or an add, that the source may be the cause. It cannot tell which it
is. The server's log says more. The app does not change the address; do that on the server.

On 2026-12-08, with default addresses, Readarr 0.4.18.2805 found nothing by name and Bookshelf
0.4.21.182 answered most searches by name with an error. On 2026-12-09 Readarr, pointed at
`https://api.bookinfo.pro`, found authors and books by name, while Bookshelf with its default source
answered every name search with an error (its own call to Goodreads was refused) and could still look up
and add by id. No answer of "too many requests" or "unavailable" came that day. That can change at any
time.

Back to [Home](Home).
