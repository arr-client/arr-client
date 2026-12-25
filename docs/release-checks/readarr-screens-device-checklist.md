## Readarr screens: device checklist

**Nobody has run this list.** Every box is unchecked and no result is recorded. The Readarr screens were
tested at widget level over recorded fixtures and with fakes. No screen of Readarr was opened on an
emulator in the round above. What Readarr offers and what is missing is in
[readarr-parity.md](../product/readarr-parity.md).

How to run it: a release build of the commit that is tagged, a Readarr 0.4.18.2805 and a Bookshelf
0.4.21.182 with a working metadata source (set on the server) and a few authors of mixed state (one with
every book on disk, one with some, one missing and monitored, one unmonitored, one with a stalled download
in the queue, one with a download the server will not import, one with a tag, one with a book that is not
out yet), a root folder with the folder of an author that is not in the library, and an import list. The
steps and the words for **Light, dark and true black**, **TalkBack** and **200%** are those of the Sonarr
checklist above. State must always be a word and an icon as well as a colour. Write the date, device, Android
version, server version and the commit beside a box when you tick it; leave the box empty if you did not run
the step.

Do not read a box here as a result. A step that fails is a new issue, not an edit of this list. Run every
step that moves, rewrites or deletes files on a library you can lose.

### Readarr: what is left to run

All 39 steps below are unchecked. The order that covers the most with the fewest steps is:

1. **Readarr page**, **Books page rails**, **Missing shelf**, **Books library**, **Sort, filter and display**, **Author page**, **New books fact**, **Books as covers**, **Filter the books**, **Previous and next author**, **Book page**, **Books below the cutoff**, **Series of a book**.
2. **Monitoring**, **Search and interactive search**.
3. **Search and add**, **Add a book**, **Search for it now**, then **Edit author** and **Delete** on an
   author you can lose.
4. **Queue**, **Manual import**, **History and blocklist**.
5. **Wanted**, **Calendar**, **Home and health**, **Notifications**.
6. **Selection**, **Server commands**, **Unmatched files**.
7. **Change quality**, **Change edition**, **Preview rename**, **Preview retag**, **Delete a book file**,
   on files you can lose.
8. **Statistics**, **Status**, **Import lists**.
9. **TalkBack** and **200%** on every step that names them, once, on the phone.

The steps that only a real server can answer are **Monitoring**, **Add a book**, **Search for it now**,
**Edit author**, **Delete**, **Selection**, **Server commands**, **Manual import**, **Unmatched files**,
**Change quality**, **Change edition**, **Preview rename**, **Preview retag** and **Delete a book file**.

### Readarr page and library

- [ ] **Readarr page.** Open Readarr from the services strip at the bottom of Home (Home has no tiles since discovery-first slice 6). Expect Needs attention (only when something needs
  it), Upcoming books with covers, Downloading now with live progress, Recently added, This week, Your
  books and the shortcuts. A part that fails says so and offers **Retry**. Themes: [ ], [ ], [ ]. TalkBack:
  [ ]. 200%: [ ].
- [ ] **Books page rails.** Open Readarr from the services strip at the bottom of Home with new books and releases to come. Expect the page
  to start with **Recently added** (books that arrived in the last 14 days) and **Coming soon** as rows of
  covers, each cover with a corner chip that has an icon and a word and a line under the title; a row with
  nothing in it is left out; there is no Needs attention block (a stuck download and a server error are on
  the Service health page in Settings). **See all** opens the library or the calendar. Turn the server off
  and pull down: the rows stay with a dim dot and "Read at" and the reason in words, with **Retry**. With
  third-party artwork off the covers are typographic tiles and the capture shows no image request. Themes:
  [ ], [ ], [ ]. TalkBack: [ ] (each cover read as title, state, line and place). 200%: [ ]. 300%: [ ].
- [ ] **Missing shelf.** With a Readarr that has released books it does not have, open its page. Expect a
  Missing block after Downloading now with up to 8 red cards (portrait cover, "Author - Book", the series
  when known, the release year, the word Missing), the total, and **See all missing** opening Wanted. Tap
  **Search** under a card: expect a message that Readarr accepted a search for that book and the button to
  read Searching meanwhile. Turn third-party artwork off in Settings: expect placeholders. With nothing
  missing the block is not there. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Books library.** Open the Library and its Books tab, with its two views, Authors and Books. Expect a
  tile for each with its state in an icon, a word and a colour. The app remembers the last view. Themes:
  [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Sort, filter and display.** Each sort key in both directions, the quick filters, the facet filters
  and the display options; what you chose is kept after leaving. Filter chip labels wrap. Themes: [ ], [ ],
  [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Author page.** Open an author. Expect the header, the monitored switch, the facts, the books ordered
  **By release date** and **By series** (the series are asked only then; a failure offers **Retry series**
  and keeps the date list), each book with its switch and a search that asks first. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **New books fact.** On three authors set to All new books, Only newer books and No new books in
  **Edit author**, open each. Expect under Details a fact **New books** with those words; for No new books
  an orange chip with a warning icon, the sentence that new books will not be monitored so will not reach
  Wanted, and an **Edit author** button opening the edit sheet. After saving a change the fact shows the
  new words without reopening the page. With the server stopped, open the page from the saved copy: the
  words stay, the saved notice shows the age and **Edit author** is off. Themes: [ ], [ ], [ ]. TalkBack
  reads one item such as "New books: No new books, warning": [ ]. 200%: [ ].
- [ ] **Previous and next author.** Open the Authors tab once, then an author in the middle, the first and
  the last. Expect **Previous author** and **Next author** under the header, in sort name order, left out
  at the ends, each opening the neighbour with Back returning to where you came from; a phone that never
  opened the library shows none. Themes: [ ], [ ], [ ]. TalkBack names the author: [ ]. 200%: [ ].
- [ ] **Books as covers.** Open an author with a few books: the books are already a shelf of portrait
  covers (two columns on a narrow phone, more on a tablet, one at large text), in the order chosen
  (**By release date** or **By series**, with the series name above its covers and the position in the
  series, "2 of 5", under each cover), each with its title in two lines, the year and the state as a small
  chip in the bottom corner with an icon, a word and a colour (Missing red, Downloading purple, Downloaded
  green); a tap opens that book, and a long press or the three-dot button on a cover has the monitored
  switch and the search for that book. **List** switches to rows, and the choice is still there after the
  app is closed and an author opened again. With artwork switched off the covers show a placeholder. Themes: [ ], [ ], [ ]. TalkBack reads the book, author, year
  and state as one button: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Filter the books.** On an author with many books of mixed state, look at the chips above the books.
  Expect All, Missing, Monitored and Unmonitored, each with its count ("Missing 4"), at least 48 dp high and
  wrapping at large text with no word cut off. Tap **Missing**: the chip turns red with an icon and the
  word, only the released, monitored books without a file stay, and a line says "N of M books". The same
  with **By series** (a series heading with no matching book is left out) and with **Covers**. A filter that
  matches nothing says "No missing books" with **Show all**; with the server stopped and the page showing
  saved data it says the books may be out of date instead. Leave the author and come back: the filter is
  still there until the app is closed. Themes: [ ], [ ], [ ]. TalkBack reads each chip with its count and
  whether it is selected: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Book page.** Open a book. Expect the release date, rating, pages, genres, series, the editions and
  each file with its quality, whether the cutoff is met, size and date. Themes: [ ], [ ], [ ]. TalkBack:
  [ ]. 200%: [ ].
- [ ] **Books below the cutoff (#780).** Open a book with a file below the quality cutoff: under the state
  line an orange line with an upgrade icon says "1 file below the quality cutoff" (a count for more),
  with **Search for upgrades**, which sends one book search and says it was accepted; the green
  Downloaded stays. A book whose files all reach the cutoff shows no line; while the files load, or when
  they cannot be read, there is no line either. At 320 dp and at 200% and 300% text the line wraps.
  Themes: [ ], [ ], [ ]. TalkBack: [ ] (the line is one item with the count, the button reads "Search
  for upgrades, Author - Book"). 200%: [ ].
- [ ] **Series of a book.** Open a book that belongs to a series of several books, with some of them in the
  library and some not, then a book of no series. Expect a **Series** section with the series name and
  **Book N of M**, a strip of portrait covers in series order, each with its place, title and state as an
  icon, a word and a colour (Downloaded green, Missing red, Downloading purple), the open book marked
  **This book** and in its place; a tap on any other book opens it, a book the phone has not saved
  (open a book from the Calendar before its author) shows its place and **State not read** and still opens,
  and a book of no series shows no section. A
  series of more than 40 books shows 39 and the open book, with how many more there are. Switch the
  network off and pull to refresh: the strip stays with its age and **Retry**. With artwork switched off
  the covers show the position number. Themes: [ ], [ ], [ ]. TalkBack reads place, title and state as one
  button: [ ]. 200%: [ ]. 300%: [ ].

### Actions

- [ ] **Monitoring.** From the author and the book page switch monitoring off and on. Expect only that to
  change. Themes: [ ], [ ], [ ]. TalkBack: [ ].
- [ ] **Search and interactive search.** Search automatically for an author and a book, then open
  **Interactive search**: each release with its indexer, size, quality, seeders and its rejections; grab
  one that is refused and expect the app to say so before it sends. TalkBack: [ ]. 200%: [ ].
- [ ] **Search and add.** Search for an author, then a book. If the server's metadata source is down,
  expect the message that says it may be the cause. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Add a book.** Add the book of an author you do not have with **Only this book**. Expect the author
  added with that one book monitored. TalkBack: [ ].
- [ ] **Search for it now.** The same with **Search for it now** on. Expect one search for that book.
- [ ] **Edit author.** Change the quality profile, metadata profile, **Monitor new books** and tags. A new
  metadata profile asks first. No path field. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **No change while Readarr refreshes the author (#599).** Start a refresh of an author and, while it is queued or running, switch the author
  off, edit the author and edit a selection that includes it. Expect each to send nothing and to say that Readarr is refreshing, and the selection
  to be refused whole. Book monitoring is not refused. After the refresh has ended the same changes are sent. Themes: [ ], [ ], [ ]. TalkBack: [ ].
  200%: [ ].
- [ ] **Delete.** Delete an author and a book you can lose. Expect the folder, the number of files and their
  size named, Delete files off at first, and the exclusion off. TalkBack: [ ]. 200%: [ ].
- [ ] **Selection.** Select several authors; set monitoring, profile, tags; **Rename files**; delete; search.
  Expect Rename files to say why it sends nothing while the server's **Rename books** is off. Themes:
  [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Server commands.** Update all, RSS sync and Search all missing: each asks first, shows its progress
  and its outcome. TalkBack: [ ].
- [ ] **Unmatched files.** Open it from the Readarr page. Match a file to a book (it stays where it is),
  delete one file, and run **Add missing authors**. TalkBack: [ ]. 200%: [ ].
- [ ] **Change quality.** On a book file. Expect the question, the file named, and nothing changed on disk.
  TalkBack: [ ].
- [ ] **Change edition.** Pick another edition. Expect what happens to the files named for the server you
  have (Readarr keeps them on the edition they were imported as, Bookshelf puts them on the new one).
  TalkBack: [ ].
- [ ] **Preview rename.** Turn **Rename books** on in the server, open the preview for an author and for a
  book, untick one file and run it. Expect no path typed, the list read again before it is sent, and the
  progress. With the setting off expect that nothing is offered. TalkBack: [ ]. 200%: [ ].
- [ ] **Preview retag.** The same for retag; expect the warning that files are rewritten, and, with tag
  scrubbing on, that other tags are erased. A file in a Calibre library cannot be ticked. TalkBack: [ ].
  200%: [ ].
- [ ] **Delete a book file.** On a file you can lose. Expect the file named and the other files kept.

### Activity, Wanted, calendar

- [ ] **Queue.** Expect each entry with the author and book, the cover where there is one, progress, status
  and a stalled entry marked Needs attention. A download the server could not match keeps its release name
  and offers the manual import. Remove one entry with and without the block. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Manual import.** Import a file into a book that already has files. Expect the warning that the
  server deletes every file the book has, in any format, and the edition chosen. TalkBack: [ ]. 200%: [ ].
- [ ] **History and blocklist.** Filter by event and quality; **Mark as failed** on a grabbed event; the
  blocklist by protocol and removing an entry. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Wanted.** Missing and Cutoff unmet, each sort key, monitored and unmonitored, and **Monitor
  selected**. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Calendar.** The month and week, with **Show unmonitored**. Themes: [ ], [ ], [ ]. TalkBack: [ ].
  200%: [ ].
- [ ] **Home and health.** No longer applies (discovery-first slices 5 and 6): Home has no Needs attention and no Coming up; a book not out yet is in Coming soon on the Tonight feed. Was: Needs attention on a server problem; Coming up with a book that is not out yet.
- [ ] **Notifications.** Grab and import of a book; the notification names the author and book. Notifications
  need a physical phone.

### Statistics, status, import lists

- [ ] **Statistics.** The totals, books on disk against missing, **Most missing** (the ten authors with the
  most missing books, each with the Missing icon and "N books missing", a row opening the author, the
  figures adding up to the missing total), authors by quality profile, the largest authors, by tag; each
  figure opens the filtered library; each chart as a table. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Status.** Version, health, disk space, root folders, scheduled tasks, updates and events; read only.
  TalkBack: [ ]. 200%: [ ].
- [ ] **Import lists.** Each list with its source, what it monitors, its profiles and folder; read only.
  TalkBack: [ ].
