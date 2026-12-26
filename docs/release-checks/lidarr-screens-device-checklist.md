## Lidarr screens: device checklist

**Nobody has run this list.** Every box is unchecked and no result is recorded. The Lidarr screens were
tested at widget level over recorded fixtures and with fakes.
[Round 3](lidarr-against-real-servers.md#round-3-the-whole-lidarr-module-on-main-against-both-versions) ran the app's adapters for every request these steps send, on both versions, and
opened no screen; it is not a result for any box here.
[Round 2](lidarr-against-real-servers.md#round-2-the-lidarr-work-merged-since-round-1-and-a-first-look-at-the-screens) opened most of them
once on an emulator (light theme, default text size, no TalkBack); that is not a result for any box here.
What was [merged after it](lidarr-against-real-servers.md#after-round-2-merged-without-an-emulator-run) has not been opened on an
emulator at all.
What Lidarr offers and what is missing is in [lidarr-parity.md](../product/lidarr-parity.md).

How to run it: a release build of the commit that is tagged, a Lidarr 3.1.6.5079 and a Lidarr 2.0.7.3849
with a few artists of mixed state (one with every track on disk, one with some tracks on disk, one missing
and monitored, one unmonitored, one with a stalled download in the queue, one with a download that Lidarr
will not import, one with a tag, one with an album that is not out yet), a root folder with the folder of
an artist that is not in the library, and an import list. The steps and the words for **Light, dark and
true black**, **TalkBack** and **200%** are those of the Sonarr checklist above. State must always be a
word and an icon as well as a colour. Write the date, device, Android version, Lidarr version and the
commit beside a box when you tick it; leave the box empty if you did not run the step.

Do not read a box here as a result. A step that fails is a new issue, not an edit of this list. Known
problems that a step can meet: a manual import that replaces files whose names are already taken in the artist folder can delete the old files and import
nothing, on 2.0.7 and 3.1.6.5079 ([#593](https://github.com/arr-client/arr-client/issues/593)), a monitor option applied after None leaves the artist unmonitored
([#594](https://github.com/arr-client/arr-client/issues/594), fixed in the app afterwards, [the record](lidarr-a-monitor-option-monitors-the-artist-594.md#lidarr-a-monitor-option-monitors-the-artist-594)), monitoring an album from the artist or album page while Lidarr does the first
scan of a new artist is undone by Lidarr when the scan ends, and
[#660](https://github.com/arr-client/arr-client/issues/660) (albums by type was built; it asks for every album at once, see [the record](lidarr-albums-by-type-in-statistics-660.md#lidarr-albums-by-type-in-statistics-660)).

### Lidarr: what is left to run

All 45 steps below are unchecked. On a phone, with a release build of the tagged commit, a Lidarr 3.1.6.5079
and a Lidarr 2.0.7.3849, the order that covers the most with the fewest steps is:

1. **Lidarr page**, **Music library**, **Sort, filter and display**, **Artist posters and covers**,
   **Artist page**, **New albums fact**, **Previous and next artist**, **Filter the albums**, **Album page**, **Old or failed read on the artist and album pages**, **Albums below the cutoff**, **Track file card**.
2. **Monitoring**, **Search automatically and interactive search**.
3. **Search and add an artist**, **Add an album**, **Search for it now**, **Add an album during the first
   scan**, then **Edit artist** and **Delete** on an artist you can lose.
4. **Queue**, **Manual import** (one download that Lidarr will not import), **History and blocklist**, **History album covers**.
5. **Wanted**, **Calendar**, **Recently added after a multi-album import**, **Home and health**, **Notifications**, **Retry after a lost network**.
6. **Selection**, **Selection actions**, **Server commands**.
7. **Change quality**, **Change edition**, **Preview rename**, **Preview retag**, **Delete a track file**,
   on files you can lose.
8. **Statistics**, **Status, scheduled tasks, updates, events**, **Import existing artists**, **Import
   lists**.
9. **TalkBack** and **200%** on every step that names them, once, on the phone.

The steps that only a real server can answer, and that no widget test stands in for, are **Monitoring**,
**Add an album**, **Search for it now**, **Add an album during the first scan**, **Edit artist**, **Delete**,
**Selection actions**, **Server commands**, **Manual import**, **Import existing artists**, **Change quality**, **Change edition**, **Preview
rename**, **Preview retag** and **Delete a track file**.

### Lidarr page and library

- [ ] **Lidarr page.** Open Lidarr from the services strip at the bottom of Home (Home has no tiles since discovery-first slice 6). Expect Needs attention (only when something needs it),
  Upcoming releases with album covers, Downloading now with live progress, Recently added, This week, Your
  music and the shortcuts. Pull to read again; a part that fails says so and offers **Retry**. Themes: [ ],
  [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Missing shelf.** With a Lidarr that has released albums it does not have, open its page on a
  320 dp phone. Expect a Missing block after Downloading now with up to 8 red cards (square cover,
  "Artist - Album", the year, "N of M tracks on disk", the word Missing), the total, and **See all
  missing** opening Wanted. Tap **Search** under a card: expect a message that Lidarr accepted a search
  for that album and the button to read Searching meanwhile. Turn third-party artwork off in Settings:
  expect placeholders. With nothing missing the block is not there. Themes: [ ], [ ], [ ]. TalkBack: [ ].
  200%: [ ]. 300%: [ ].
- [ ] **Music library.** Open the Library and its Music tab. Expect one tile for each artist with its
  state in an icon, a word and a colour (Downloaded, Partly downloaded, Missing, Unmonitored, Unreleased,
  Downloading, Needs attention), Continuing or Ended, and the tracks you have of the tracks wanted. An
  artist whose download stalls reads Needs attention. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Sort, filter and display.** Each sort key in both directions; the quick filters (Monitored,
  Missing, Continuing, Ended); filters on artist type, genre, metadata profile, quality profile and tag;
  each display option. What you chose is kept after leaving. Filter chip labels wrap and none is cut off.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Artist posters and covers.** On 2.0.7, an artist in the library shows its poster, or the placeholder
  when the server holds none; the queue, Recently added and Downloaded today show album covers. Themes:
  [ ], [ ], [ ].

### Artist and album

- [ ] **Artist page.** Open an artist. Expect the header with a bar and "N of M tracks on disk" (green when every track has a file, orange otherwise, hidden without tracks), the monitored switch, **Search automatically**,
  **Interactive search**, the overview, type, status, genres, rating, next and last album where the server
  sends them, quality profile, metadata profile, tags, path, the links, the discography grouped by type
  with each album's secondary types, date, track count, state, monitor switch and search button, and the
  history. More than six links are behind **Show N links**. The three-dot **More actions** button has Edit
  artist, Refresh metadata, Rescan files, Preview rename, Preview retag and Delete artist. A part that
  cannot be read says so and offers **Retry**. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **New albums fact.** On three artists set to All new albums, Only newer albums and No new albums in
  **Edit artist**, open each. Expect under Details a fact **New albums** with those words; for No new
  albums an orange chip with a warning icon, the sentence that new albums will not be monitored so will
  not reach Wanted, and an **Edit artist** button opening the edit sheet. After saving a change the fact
  shows the new words without reopening the page. With the server stopped, open the page from the saved
  copy: the words stay, the saved notice shows the age and **Edit artist** is off. Themes: [ ], [ ], [ ].
  TalkBack reads one item such as "New albums: No new albums, warning": [ ]. 200%: [ ].
- [ ] **Previous and next artist.** Open the Music tab once, then an artist in the middle, the first and
  the last. Expect **Previous artist** and **Next artist** under the header, in sort name order, left out
  at the ends, each opening the neighbour with Back returning to where you came from; a phone that never
  opened the library shows none. Themes: [ ], [ ], [ ]. TalkBack names the artist: [ ]. 200%: [ ].
- [ ] **Albums as covers.** On an artist with a few albums, tap **Covers** level with the first group
  heading. Expect the same groups as a wall of square covers (two columns on a narrow phone, more on a
  tablet, fewer at large text), each with its title in full, the year, the state as an icon, a word and a
  colour (Missing red, Downloading purple, Downloaded green), and a thin bar of the tracks on disk; a tap
  opens that album, and the three-dot button on a cover has the monitored switch and the search for that
  album. **List** goes back, and the choice is still there after the app is closed and the artist opened
  again. With artwork switched off the covers show a placeholder. Themes: [ ], [ ], [ ]. TalkBack reads
  the album, type, year, state and tracks as one button: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Filter the albums.** On an artist with many albums of mixed state, look at the chips above the
  discography. Expect All, Missing, Monitored and Unmonitored, each with its count ("Missing 4"), at least
  48 dp high and wrapping at large text with no word cut off. Tap **Missing**: the chip turns red with an
  icon and the word, only the released, monitored albums that lack tracks stay, a group with none is left
  out, and a line says "N of M albums". Missing also lists partly downloaded and downloading albums (orange and purple rows, not red), so it can hold more than the server's Wanted list for that artist. The same in the wall of covers. A filter that matches nothing says
  "No missing albums" with **Show all**; with the server stopped and the page showing saved data it says
  the albums may be out of date instead. Open another artist: it starts on All. Themes: [ ], [ ], [ ].
  TalkBack reads each chip with its count and whether it is selected: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Album page.** Open an album. Expect a link to its artist, the monitored switch, the search and
  interactive search, "N of M tracks on disk" with a bar under the header (green when complete, orange otherwise, hidden without tracks), Details (genres, rating, total length, edition in use, disambiguation
  and secondary types, where the server sends them), the links, **Change edition** when there is more than
  one edition, the tracks by disc with number, length and state, and the history of the album. Themes: [ ],
  [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Old or failed read on the artist and album pages.** Open an artist and an album, go back, stop
  Lidarr (or turn the phone offline) and open them again. Expect at the top a dim dot and "Read at"
  with the time, spoken by TalkBack as "Last read at" and the time without being announced, the line
  "Changes and searches wait until this is read again.", an icon by the kind of failure (a cloud with a
  line through it when the server does not answer, a lock when the sign-in is rejected, a barred circle
  when the account may not read it) with the reason in grey text (announced once) and a **Retry** of at
  least 48 dp at the start edge; while the page is read again with no failure there is no progress bar;
  no red, no grey strip, the saved
  albums or tracks still shown and the monitor switch, the searches and the edits off. Start Lidarr and
  tap **Retry**: the stamp goes. With only the albums, tracks or history failing, that section says
  "Albums could not be read. Try again." (or the tracks or history) with its own Retry. Themes: [ ], [ ],
  [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Track file card.** A track with a file shows whether the quality cutoff is met (icon and words),
  quality, codec, bit rate, sample rate, bit depth, channels, size, date added, release group, scene name
  and path, leaving out what the server does not send, with **Change quality** and the delete button.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Albums below the cutoff (#780).** Open an album on disk with at least one track file below the
  quality cutoff: under the state line an orange line with an upgrade icon says "N of M files below the
  quality cutoff", with **Search for upgrades**, which sends one album search and says it was accepted;
  the green Downloaded stays. An album whose files all reach the cutoff shows no line; while the tracks
  load, or when they cannot be read, there is no line either. At 320 dp and at 200% and 300% text the
  line wraps. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the line is one item with the count, the button reads
  "Search for upgrades, Artist - Album"). 200%: [ ].
- [ ] **Change quality.** **Change quality** on a file card, then another quality: it asks first, naming the
  track; cancelling sends nothing. After it the server holds the new quality and the file on disk is
  unchanged. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Change edition.** On an album with several editions, **Change edition**: **Let Lidarr switch
  editions** is off to start with, and the question says the files are matched again and what can happen to
  one that does not match. Cancelling sends nothing. After it the server uses the chosen edition, no file
  was moved, and the app shows which tracks still have a file. Use an album you can lose. Themes: [ ], [ ],
  [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Preview rename.** From **More actions** on an artist and on an album, with files whose names differ
  from Lidarr's naming format: each file shows its current and new path and starts ticked. Untick one and
  rename: it asks with the count and says the app cannot undo it, shows progress and the outcome, and only
  the ticked files change on disk; with nothing to change it says "Nothing to rename". If the files change on
  the server while the list is open, nothing is sent. Use files you can lose. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Preview retag.** The same for **Preview retag**: each file shows the tags with their old and new
  values and starts ticked; the question says the audio files are rewritten and that the app cannot undo it;
  after it the tags of the ticked files are changed and they are no longer listed ("Nothing to retag" when
  none is left). Use files you can lose. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Delete a track file.** On a track with a file, **Delete file** names the track, says the track
  stays in the library and that the server may download it again when its album is monitored, and asks
  first; cancelling sends nothing; after it the file is gone on the server. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].

### Actions

- [ ] **Monitoring.** Switch an artist and an album off and on, from the artist page's rows and from the
  album page; each says what it did and the server holds it. Choose a monitor option for an artist and
  expect the albums to be monitored as the option says (All, Future, Missing, Existing, First, Latest,
  None). On an unmonitored artist, every option but None shows "also monitors the artist" before Apply
  and the artist reads monitored afterwards. Select two artists, one unmonitored, open Monitoring and choose
  All albums: the sheet and the confirmation say "also monitors 1 unmonitored artist", and after Set monitoring both artists read
  monitored. Themes: [ ], [ ], [ ]. TalkBack: [ ].
- [ ] **Search automatically and interactive search.** Search for an album; one search is sent. In the
  interactive search of an album and of an artist, expect each release with its quality, size, seeders,
  age and rejections ("Wrong album", "Release in queue already meets cutoff"); a rejected release asks again
  before it is grabbed. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Edit artist.** The three-dot **More actions** button, then **Edit artist**: quality profile,
  metadata profile, tags and Monitor new albums; only the fields you change are sent. There is no path or root folder field. Changing the
  metadata profile asks first and says that Lidarr removes albums; do not confirm it on an artist you
  cannot lose. Check on the server that nothing else of the artist changed. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **No change while Lidarr refreshes the artist (#495).** Start **Refresh metadata** on an artist and, while it is queued or running, switch
  the artist or an album off, choose a monitor option, edit the artist and change an edition. Expect each to send nothing, to say that Lidarr is
  refreshing and to ask you to try again, and a selection of artists that includes the refreshing one to be refused whole. After the refresh has
  ended the same changes are sent. Not tried on 2.0.7.3849 by the builder. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Delete.** **Delete artist** and **Delete album** name the item, have Delete files and the import
  exclusion off until chosen, and cancelling sends nothing; the item leaves the library and, with Delete
  files, the folder is gone. Use an artist you can lose. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Selection.** Select several artists: edit monitoring, quality profile and tags, and search; the
  result is on the server. There is no path or root folder control. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Selection actions.** On two artists, **Monitoring** and **Rename files** ask first (the rename of a
  selection has no preview); **Delete** names the titles, files and size, has Delete files and the exclusion off, and needs
  the tick. Refresh after a delete and expect the artists to stay gone. Use artists you can lose. Themes:
  [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Server commands.** **Update all**, **RSS sync** and **Search all missing** each ask first, show
  progress and outcome, and show as running when the server already runs them. Use a small library.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].

### Search and add

- [ ] **Search and add an artist.** Search for an artist by name. Expect artists and albums as results with
  type, disambiguation, genres, status and rating (albums: artist, year, type, tracks); one already in the
  library says so. Add with a root folder, quality profile, metadata profile, a monitor option (try each),
  Monitor new albums, a tag and **Search for it now** on and off; the artist is on the server as
  chosen. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Add an album.** Add an album of an artist that is not in the library, with monitor "None". Expect the
  artist created and monitored, the album still monitored after a minute and listed in Wanted, and no other
  album of the artist monitored. Themes: [ ], [ ], [ ]. TalkBack: [ ].
- [ ] **Search for it now.** Add an album with the switch on, once of a new artist and once of an artist in
  the library: the server's command list shows one search, for that album only (for the new artist after its
  scan, and none if the album is not released yet). With the switch off there is no search. Themes: [ ],
  [ ], [ ]. TalkBack: [ ].
- [ ] **Add an album during the first scan.** Add an album of a new artist with many releases, then at once
  add a second album of that artist. Expect the app to say that Lidarr is still scanning the artist and that
  nothing was sent, and the server to hold no change for the second album. When the scan has finished, add it
  again, or monitor it if Lidarr lists it by then, and expect it to stay monitored. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].

### Activity, Wanted, calendar

- [ ] **Queue.** With Lidarr downloads in the queue, each entry names the artist and album with its cover
  and shows release name, quality and progress; one that cannot be imported says it needs a manual import.
  **Remove** asks what to do with the client's copy and whether to block. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Manual import.** Open the entry that Lidarr will not import. Expect the files, each matched to an
  artist, album and tracks, the rejections, and a confirmation that says Lidarr deletes the file each
  chosen track already has (with its extra files) and may remove the whole download; after it the track
  files are on the server. Files matched to different releases of one album cannot be imported together.
  Use a download and tracks you can lose, and note the file names already in the artist folder: on 2.0.7 and 3.1.6.5079 Lidarr deleted the old files and imported
  nothing when the names were taken (the app now warns and reports, it does not prevent it, [#593](https://github.com/arr-client/arr-client/issues/593)). Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **History and blocklist.** History names each event with its album; the event and quality filters
  narrow it; **Mark as failed** asks first and adds a blocklist entry; the blocklist filters by protocol
  and removes an entry after a confirmation. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **History album covers (#778).** Activity, History of a Lidarr service at 320 dp: each event shows the
  square cover of its album beside the event word and its icon in the state colour (Download failed in the
  error colour); an event whose album has no picture keeps its event icon; the album's history shows
  covers too, while an artist's history keeps its event icons where the server sends no album. Switch third-party artwork off: placeholders only, and the server log shows no
  picture request. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the cover is not read, the row reads as before).
  200%: [ ] (and 300%: nothing clipped).
- [ ] **Wanted.** Missing and Cutoff unmet; the sort keys and both directions; monitored or unmonitored;
  **Monitor selected**; search one, several and all. An album that is not out yet does not read Missing.
  On 2.0.7 there is no "Last searched" sort and no row reads "Never searched".
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Calendar.** Albums appear on their release day with cover and state; one that is not out yet reads
  Unreleased. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Recently added after a multi-album import.** Import at least ten albums of ten or more tracks each
  (on 3.1.6.5079 and on 2.0.7.3849), then open Home and the Lidarr page. Expect one tile or card for each
  album, newest first, with its cover, not only the last four or five; the app reads at most 5 pages of
  history. With fewer than ten albums in the last week and more history than five pages hold, a line says
  "Showing the latest N albums. Older albums are not shown." With the server stopped after the first page
  (or a proxy that fails the second), the albums read stay with the age, the failure and **Retry**, never an
  empty list. Pull down reads again. With artwork off: placeholders. Themes: [ ], [ ], [ ]. TalkBack
  reads the line: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Home and health.** No longer applies (discovery-first slices 5 and 6): Home lists no health issues; they are on the Service health page. Was: Home lists the health issues Lidarr reports, in Lidarr's words; a failing read
  says so and offers **Retry**. Themes: [ ], [ ], [ ]. TalkBack: [ ].
- [ ] **Notifications.** After the switches are on, a failed or stuck Lidarr download and an import raise a
  notification that opens the right entry. TalkBack: [ ].
- [ ] **Retry after a lost network.** With Lidarr unreachable, an error banner offers **Retry**. It also reads
  again by itself: every minute while it is shown, when you come back to the app, and when the phone changes
  to another network. TalkBack: [ ].

### Statistics, status, import

- [ ] **Statistics.** Totals, tracks on disk against missing, **Most missing** (ten monitored artists, count in the Missing tone with icon and words, a bar, a row opens the artist, the footer counts what unmonitored artists miss; no card when nothing is missing), artists by quality profile, type and tag, the
  largest artists, **All albums by type** (its own progress and Retry; the figures add up to the albums of the library, monitored or not; a library over the limit reads "too large" on this card only), **Show as table**, and a figure opens the library filtered to it. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Status, scheduled tasks, updates, events.** Each block reads on its own, events filter by level,
  and no control changes the server. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Import existing artists.** The folders that are no artist yet are listed and matched by name; a
  folder with several artists of that name or with none is not ticked; add one. Expect the artist to point
  at its folder, nothing moved or renamed on disk, and no field to type a path. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ].
- [ ] **Import lists.** One read-only row for each list: name, source, automatic add, what it monitors,
  search, profiles and root folder; no address, token or setting, and nothing can be changed. Themes: [ ],
  [ ], [ ]. TalkBack: [ ]. 200%: [ ].
