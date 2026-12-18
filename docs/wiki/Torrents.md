# Torrents

A qBittorrent service has a **Torrents** button on its page (Home, then the service). The screen lists
every torrent qBittorrent has. It is read only: the app does not pause, remove or add a torrent,
change a limit, a category or a tag, or touch qBittorrent's settings.

## The service page and the Home tile

The tile of a qBittorrent service on Home, and its page, count the torrents in words and icons:
purple for downloading, green for completed or seeding, orange for stalled and for paused or
stopped, red for an error. They show the download and upload speed, the speed limits qBittorrent
has set (as numbers; the app cannot change them), whether qBittorrent is connected, firewalled or
disconnected, the free disk space, the totals it has downloaded and uploaded, and the share ratio.
**Firewalled**, **Disconnected** and free space under 5 GiB are warnings: the tile turns to
Warning, and they appear under Health and Disk space on Home. No notification is sent for them.
Everything comes from the same read as the Torrents screen, so it costs no extra request. While the page, or the qBittorrent tile and counters on Home, is on screen and the app is in front, that read repeats about every 4 seconds (up to 30 seconds after a failure), so the counts and speeds stay current and the graph below gets a reading each time.

Under the counts, **Speed over the last minutes** draws two lines of what the app read while the page
was open, up to the last 10 minutes: download as a solid line in purple with a down arrow, upload as a
dashed line in green with an up arrow. The words under the title give the speed now and the highest in
the window for each line, and **Show as table** gives the same numbers. Until two readings exist the
page says it is collecting them. When qBittorrent cannot be read, the lines stop and say so: a missing
reading is a gap, never a zero. qBittorrent keeps no history of speeds, so the graph is kept in memory
only, starts again when you reopen the page and is never saved to the device.

## The board

At the top of the board a strip shows the download speed and the upload speed now, each with the limit qBittorrent has set (as a number, or "no limit"), and the connection as a badge with an icon and a word: **Connected** in green, **Firewalled** in orange, **Disconnected** in red, or "Connection not reported" in grey. Under a firewalled or disconnected badge one sentence says what it means, for example that qBittorrent has no connection and torrents cannot download or seed. So when every torrent is Stalled you can see on the same screen whether the client is disconnected. The strip comes from the same read as the list, so it costs no extra request and moves with the list about every 4 seconds. It is not shown while the list is first loading, or when qBittorrent sent no server state. When a read fails, the strip stays in grey with the last numbers and says how long ago they were read, never a zero. The app cannot change a limit or switch the alternative limits.

Each torrent is a tinted row with its state in words and an icon, a progress bar with the percent,
and what is known of it: size, download and upload speed, time left, share ratio, seeds and peers, the
day it was added, its category and its tags.

| Colour | States |
|---|---|
| Purple | Downloading, Getting metadata |
| Green | Completed (also "Completed, paused", "Completed, stopped" and "Completed, queued"), Seeding, Seeding idle |
| Red | Error, Missing files |
| Orange | Stalled, Queued, Paused, Stopped |
| Grey | Checking, Allocating, Moving, and a state the app does not know (it says "Unknown state" and the name qBittorrent sent) |

qBittorrent 4.4 says **Paused** and 5.x says **Stopped**; the board uses the word of the version it
reads, and counts both under **Paused or stopped**. For an error, qBittorrent 5.x newer than 5.3 may
give a reason; it is shown cut short and with addresses and paths hidden.

## Find, filter and sort

- The chips at the top count the torrents (All, Downloading, Completed, Seeding, Paused or stopped,
  Stalled, Error) and filter by one of them. Seeding is what qBittorrent calls uploading: seeding,
  idle seeding, forced seeding, waiting to seed and checking before seeding. Most of these are also
  counted in Completed; a torrent that is checking before it seeds shows as Checking and is in Seeding only.
- **Sort by** name, added (newest first), progress, speed and size (largest first), time left
  (soonest first, torrents with no estimate last), ratio (highest first, unknown last) and seeds
  (most first). Equal torrents are put in name order.
- The name box ignores case and accents.
- Category and tag choices appear when qBittorrent has any.
- The sort and the filters are kept for the next visit. The text in the name box is not.
- The list reads again by itself about every 4 seconds while it is on screen and the app is in front, so the progress, speeds and time left move without a pull. It keeps its place, the search text, the filters and the sort. It stops when you open a torrent, leave the screen or switch to another app, and reads again when you come back. If qBittorrent stops answering, the wait grows to 30 seconds and the last list stays with its age; it goes back to 4 seconds when a read works.
- Pull down, or **Refresh**, to read again at once. After the first read only what changed is fetched. If
  qBittorrent cannot be reached, the last list stays with its age and a **Retry** button.

## What a torrent is for

When a Sonarr, Radarr, Lidarr or Readarr is added and has the torrent in its queue, the torrent's row and
its screen say what it is for: "For: Show Name, S01E02" (or the movie, album or book), with its poster or
cover and the state of the item in colour, icon and word. Tap that line to open the series, movie, album
or book; tap the rest of the row to open the torrent. A season pack says "For N items" and lists them
(five, then "and N more"). With more than one library service added, the line names the service.

The match is made on the torrent's hash alone, against the download ID the library service gives its
queue entry. The app never guesses from the name, so a torrent you added by hand, or one the library has
already imported and removed from its queue, shows nothing extra: only torrents that are in a queue are
matched, and the screen says so. **In a library queue** and **Not in a queue** count the torrents and filter
the list. If a library service cannot be read, **Not in a queue** and its count are hidden and the screen
says a queue could not be read, because a torrent that shows nothing may still be in it. With third-party
artwork off, a generic icon takes the place of the poster. The app asks the library services for no more
than their queue, which it already reads, and asks qBittorrent for nothing new; while this screen is on
screen the queue is read about every 4 seconds like the Activity tab.

## Status

A qBittorrent service has a **Status** button on its page. It shows the qBittorrent version, the
Web API version and, when qBittorrent gives them, the platform and the versions of Qt, libtorrent,
Boost, OpenSSL and zlib. **Events** shows qBittorrent's log, newest first, with a filter for warnings
and errors, and keeps the newest 2000 messages. The time is the server's.

The log is read only, and the app never clears it. Before a message is shown, anything in quotes
(torrent names, folders, trackers, addresses) is hidden, and so is everything after a label such as
`Torrent:`, `File:`, `Username:` or `Path:` to the end of the line, and anything that looks like an
address, a host name, a path, an e-mail address or a key. If a quote is not closed, the rest of the
line is hidden. So some useful words are hidden with the names. A torrent name that appears in a
sentence with no label and no quote can still show; the app cannot know it is a name. qBittorrent has
no scheduled tasks or updates, so the Status page does not show those parts, and its settings are
never read.

## One torrent

Tap a row to open the torrent. It has three tabs, all read only, with the torrent's state, name and
progress above each.

- **Details**: size, what was downloaded and uploaded, what was wasted, the share ratio, the speed now
  and on average, the time left, when it was added and completed, how long it was active and seeding,
  the pieces, the connections, the seeds and peers, and whether the torrent is private (qBittorrent 5.x
  says so; 4.4 does not).
- **Files**: each file with its name inside the torrent, a progress bar with the percent, its size and its
  priority in words (Skipped, Normal, High, Maximal, Mixed). The app cannot change a priority.
- **Trackers**: each tracker with its host, its tier, its status in words and an icon (Disabled, Not
  contacted, Working, Updating, Not working), the peers, seeds, leeches and downloads it reports, and
  its message. DHT, peer exchange and local peer discovery are listed by name.

A torrent's screen reads again by itself about every 4 seconds while it is on screen, on the same terms as the list. Pull down on a tab to read again at once. If qBittorrent cannot be reached, the last answer stays with its age
and a **Retry** button. If the torrent was removed meanwhile, the screen says it no longer exists.

## What it does not show

Tracker addresses, magnet links and the folders and file paths of a torrent are never shown, because
they can carry a passkey or a name. A tracker is shown by its host only, and a tracker whose address is
an IP address, or not a web or UDP address, is shown as "Tracker N, address hidden". File names are shown
as they are inside the torrent, never with a folder on the server. A tracker's message has addresses,
paths and keys hidden.

## Limits

A qBittorrent with about 42,000 torrents (fewer when the names, folders, categories and tags are long) answers
more than the app reads at once, 64 MiB, and the app says **"This list is too large to read"** (with an error icon and a Retry button).
It then stops reading the list by itself: it reads it again only when you tap Retry, pull down or tap Refresh, or when the connection to the
server changes (a different address or sign-in makes a new connection). Opening the screen again, the queue rows and the health check do not repeat
the download. If the list has become small enough, the next tap shows it. It was measured on 5.3.1:
20,000 short torrents are 32 MB and take about 5 seconds the first time, 41,000 are 65 MB and take about 14 seconds,
and 42,600 fail. qBittorrent 4.4.5 needed 2.7 to 3.3 seconds for every read of 20,000 torrents, even when nothing changed. The screen was tested with 100000 torrents in the app's own tests.
