## qBittorrent screens: device checklist

**Nobody has run this list.** Every box is unchecked and no result is recorded. The qBittorrent screens were tested at widget level over recorded
fixtures and with fakes. No screen of qBittorrent was opened on an emulator in the round above. qBittorrent is read only in the app, so no step here
changes anything in it; what it offers and what is missing is in [qbittorrent-parity.md](../product/qbittorrent-parity.md).

How to run it: a release build of the commit that is tagged, a qBittorrent 5.3.1 (and one of 4.4.5 for the steps that name it) with a few torrents: a
downloading one (a real one from a source you may use, or a made-up one with no source), a stalled one, a completed one that seeds, a stopped or paused
one, one with a missing file, one with a category and a tag, and a private one. A second qBittorrent that is **disconnected** (the network interface
named in its settings does not exist) helps for the Health steps. Turn nothing on that you cannot turn off again. The words for **Light, dark and
true black**, **TalkBack** and **200%** are those of the Sonarr checklist above; **300%** is the largest text setting of the phone, with every label
whole and nothing cut or overlapped. State must always be a word and an icon as well as a colour. Write the date, device, Android version, server
version and the commit beside a box when you tick it; leave the box empty if you did not run the step.

Do not read a box here as a result. A step that fails is a new issue, not an edit of this list.

### qBittorrent: what is left to run

All 30 steps below are unchecked. The order that covers the most with the fewest steps is:

1. **Add qBittorrent**, **qBittorrent tile on Home** (no longer applies), **qBittorrent service page**.
2. **Torrents board**, **Filter, sort and search**, **Paused or stopped**, **Refresh**, **Keeps updating**, **Torrents board shows speeds and connection (#777)**.
3. **A torrent and its Details**, **Files and Trackers**, **Nothing private is shown**, **A torrent removed meanwhile**.
4. **Health and Disk space on Home**, **Disconnected and firewalled**.
5. **Queue rows of the library services**, **A torrent says what it is for (#729)**, **A server that is down**, **A wrong password and a wrong address**, **A long list**.
6. **qBittorrent 4.4**, **API key**, **Behind a reverse proxy**, **Update over the previous release**.
7. **TalkBack** and **300%** on every step that names them, once, on the phone.

The steps that only a real, downloading qBittorrent can answer are **Torrents board**, **A torrent and its Details**, **Queue rows of the library
services** and **A long list**.

### Connect, Home and the page

- [ ] **Add qBittorrent.** With a user name and password: **Test connection** says "Connected to qBittorrent 5.3.1"; **Add service** keeps it. A server
  of 5.x newer than the tested version shows the version note. Nothing is changed in qBittorrent. TalkBack: [ ].
- [ ] **qBittorrent tile on Home.** No longer applies (discovery-first slice 6): Home has no tiles and shows no counts; the counts are on the page. Was: the number of torrents downloading, completed or seeding, stalled, paused or stopped and in error, each with a word
  and an icon as well as its colour, the download and upload speed, and the connection. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **qBittorrent service page.** The same counts, the speed limits as numbers, the connection, the free disk space (5.3 and later only), the
  totals downloaded and uploaded and the share ratio, and a **Torrents** button. A part that fails says so and offers **Retry**. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ]. 300%: [ ].

### The Torrents board and a torrent

- [ ] **Torrents board.** Each torrent is a row tinted by state, with the state in words and an icon, a progress bar with the percent, size, speeds,
  time left, ratio, seeds and peers, the day it was added, its category and its tags. Purple for downloading, green for completed or seeding, red for
  error and missing files, orange for stalled, queued, paused and stopped, grey for checking and moving. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
  300%: [ ].
- [ ] **Filter, sort and search.** The chips (All, Downloading, Completed, Paused or stopped, Stalled, Error) show counts and filter; the sort by
  name, added, progress, speed and size; the name box ignores case and accents; the category and tag choices. The sort and filters are kept for the
  next visit and the text is not. TalkBack: [ ]. 300%: [ ].
- [ ] **Paused or stopped.** Pause a torrent in qBittorrent's own page (the app cannot). On 4.4 the row says **Paused**, on 5.x **Stopped**; both are counted
  under **Paused or stopped**. A completed one that is paused or stopped says "Completed, paused" or "Completed, stopped". TalkBack: [ ].
- [ ] **Refresh.** Pull down, then add and remove a torrent in qBittorrent: after **Refresh** only the change appears (the first read is whole, the next
  ones are small). The list keeps its place. TalkBack: [ ].
- [ ] **Keeps updating.** Open the Torrents board while a torrent downloads: its percent, speed and time left move by themselves about every 4 seconds
  without a pull; the list keeps its place, the search text, the filters and the sort. Open a torrent: the same on its screen. Open the qBittorrent
  page (the tile on Home no longer applies, discovery-first slice 6): the counts and the speeds move and the speed graph fills at about 15 readings a minute. Switch to another app for a
  minute and come back: it reads again at once and no reading was taken meanwhile. Stop qBittorrent: the last data stays with its age and the wait
  grows to 30 seconds; start it and the readings come back. TalkBack: [ ]. 300%: [ ].
- [ ] **Torrents board shows speeds and connection (#777).** Open the Torrents board while a torrent downloads: above the filter chips a strip reads "Down 4.2 MiB/s (limit 10.0 MiB/s)" with a purple down arrow, "Up 120 KiB/s (no limit)" with a green up arrow, and a badge with an icon and a word: **Connected** (green), **Firewalled** (orange) or **Disconnected** (red). With qBittorrent's network interface made unavailable so that it is disconnected, and every torrent Stalled, one sentence under the badge says "qBittorrent has no connection; torrents cannot download or seed." The numbers move about every 4 seconds without a pull. Stop qBittorrent: the strip stays, goes grey, keeps the last numbers and says "As read N minutes ago", never a zero speed; start it and the colours come back. The list and the filter chips below are unchanged. Themes: [ ], [ ], [ ]. TalkBack: [ ] (one sentence, "Connected. Down ..., up ...", not announced again at every update). 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **A torrent and its Details.** Tap a row. Details: size, downloaded, uploaded, wasted, share ratio, speeds, time left, when it was added and
  completed, time active and seeding, pieces, connections, seeds and peers, and whether it is private (5.x only). The state, name and progress stay
  above the tabs. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Files and Trackers.** Files: a card per file with its name inside the torrent, progress, size and the priority in words (Skipped, Normal, High,
  Maximal, Mixed). Trackers: the host only, the tier, the status in words and an icon (Disabled, Not contacted, Working, Updating, Not working), the
  peers, seeds, leeches and downloads, and the message; DHT, PeX and LSD are named. TalkBack: [ ]. 300%: [ ].
- [ ] **Nothing private is shown.** Not a tracker's address, not a magnet link, not a folder, not a file's folder, not a passkey, anywhere in the board
  and the torrent screen. A tracker with an IP address reads "Tracker N, address hidden". A
  tracker message with an address in it shows the address hidden.
- [ ] **A torrent removed meanwhile.** Open a torrent, delete it in qBittorrent's page, pull to refresh: the screen says it no longer exists. TalkBack: [ ].
- [ ] **A torrent says what it is for (#729).** With a Sonarr, Radarr, Lidarr or Readarr that has a torrent in its queue from this qBittorrent: on the
  Torrents board and on the torrent's screen the torrent says "For: Show Name, S01E02" (or the movie, album or book) with its poster or cover and the
  state in colour, icon and word; a tap on that line opens the item and a tap on the rest of the row opens the torrent. A season pack says "For N items"
  and lists them. With two Sonarr instances the line names the service. A torrent added by hand shows nothing extra. The chips **In a library queue**
  and **Not in a queue** count and filter, and the footnote says only torrents in a queue are matched. Stop the Sonarr: "Not in a queue" goes away and
  the footnote says a queue could not be read. Turn third-party artwork off: the generic icon shows, the state keeps its word and icon, and no
  poster is fetched. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].

### Health and what the library services show

- [ ] **Health and Disk space on Home.** No longer applies (discovery-first slices 5 and 6): Home has no Health or Disk space section; they are on the page and the Service health page. Was: a disconnected qBittorrent shows a warning "disconnected", a firewalled one "firewalled", free space under 5 GiB
  a warning; on 4.4 to 5.2 no disk space is shown, because qBittorrent does not send it. No notification is sent for them. TalkBack: [ ].
- [ ] **Disconnected and firewalled.** The connection line on the page (the tile no longer applies, discovery-first slice 6) in words and an icon for **Connected**, **Firewalled** and
  **Disconnected**. TalkBack: [ ].
- [ ] **Queue rows of the library services.** On the Sonarr, Radarr, Lidarr and Readarr queue rows and queue entries of a download that qBittorrent holds:
  "qBittorrent: 56% - Downloading, 138 KiB/s, under 1 min", and the torrent's state in words. A row whose torrent qBittorrent does not have shows no
  qBittorrent line. TalkBack: [ ]. 200%: [ ].
- [ ] **A long list.** With several thousand torrents: the board opens, scrolls, filters and sorts without freezing; the first read may take seconds; a
  later read is quick. Memory stays reasonable on a small phone. 300%: [ ].

### Failures and other servers

- [ ] **A server that is down.** Stop qBittorrent: the page and the board keep the last data with its age and offer **Retry**; the app does not
  freeze. Start it and expect it to read again by itself. TalkBack: [ ].
- [ ] **A wrong password and a wrong address.** The messages for a rejected password, a closed port, the address of another service, a sub-path with no
  qBittorrent, and a host name qBittorrent refuses (the message names the host name). After a few wrong tries qBittorrent bans your address: the message
  says the sign-in was refused. TalkBack: [ ].
- [ ] **qBittorrent 4.4.** Add qBittorrent 4.4.5 with a user name and password: it is accepted; the states read **Paused**; no free disk space is shown; a
  tracker that refuses has no message. A qBittorrent older than 4.4 is refused as too old, with its version. There is no API key on 4.4. TalkBack: [ ].
- [ ] **API key.** On qBittorrent 5.2 or later, make a key in its settings, add the service with the key: it connects and reads. A wrong key says the
  key was refused. A key behind basic authentication is explained. TalkBack: [ ].
- [ ] **Behind a reverse proxy.** The service under a sub-path, behind a sign-in page and with basic authentication: the sign-in works, the board
  reads, and a proxy's own page is named as such. TalkBack: [ ].
- [ ] **Update over the previous release.** Install this build over the one before it with your services in it: they, their sign-ins (the user name
  and password of qBittorrent) and accepted certificates are kept.
- [ ] **Light, dark and true black, and 300%.** The board, the torrent screen's three tabs, and the page (the tile no longer applies, discovery-first slice 6) in each theme and at the largest text
  size: nothing cut, overlapped or unreadable. TalkBack reads every control's name and state. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 300%: [ ].
- [ ] **Speed graph.** Open the qBittorrent service page while a torrent downloads and another seeds: after two readings a solid purple line (download) and
  a dashed green line (upload) appear with the speed now and the highest as text, a down and an up arrow in the legend, and **Show as table** gives the same
  numbers. Pause the network: the lines stop with a message, no zero is drawn; reopen the page and the graph starts again. No request beyond the board's own,
  nothing saved. Themes: [ ], [ ], [ ]. TalkBack: [ ] (reads the download and upload sentences). 200%: [ ]. 300%: [ ].
- [ ] **Sort and Seeding chip.** With a downloading, a seeding, an idle seeding and a paused finished torrent: **Time left** puts the downloading one
  first and the finished ones last; **Ratio** puts the highest first; **Seeds** the most first; the **Seeding** chip counts and shows only the seeding
  ones (idle and forced included), with its icon and word in green, and the count it says to TalkBack matches the list. Themes: [ ], [ ], [ ]. TalkBack: [ ].
  200%: [ ]. 300%: [ ].
- [ ] **A torrent with an error.** Make a torrent fail (a read-only folder): record the reason qBittorrent gives (5.x with Web API 2.17.0 or later) and
  whether the app shows it cut short and with addresses and paths hidden. No version of the round sent an error text.
- [ ] **No writes.** Look for any button that pauses, removes, adds, sets a limit, a category or a tag, or opens qBittorrent's settings: there must be
  none, and qBittorrent must show no change after a whole session.

### System pages

- [ ] **Status and Events.** Open Status from the qBittorrent service: versions, Web API version and, where qBittorrent gives them, platform, Qt,
  libtorrent, Boost, OpenSSL and zlib. Events lists qBittorrent's log newest first, paged and filtered by level, with torrent names, folders, trackers and
  addresses hidden (an unquoted torrent name can still show: record it). On 5.3.1 the time reads right (seconds), on 4.4 too (milliseconds). There is no
  Tasks or Updates section and no notification for qBittorrent. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
