# Service tiles on Home

Replaced: since discovery-first slice 6 Home is the Tonight feed with a quiet services strip at the bottom and has no tiles; see
[discovery-first.md](discovery-first.md) and [alert-inventory.md](alert-inventory.md). This page
is kept as the record of what the tiles were.

Home opens on a choice of service: one tile for each enabled instance of the
active profile, in the profile's order. The overview that Home had before (the
sections Coming up, Downloaded today, Recently added, Active downloads, Health,
Disk space, Requests, Services and Go to) is the other segment of Home,
"Overview". The choice is remembered while the app runs.

## A tile

- The service's mark, its name, the instance's name.
- How it is doing: Connected, Warning, Problem, Unauthorised, Checking, Not
  checked yet, Not supported. Each has an icon and words; colour (green, amber,
  red, from the status) tints the tile and its border and is never the only cue.
  Unauthorised is a refused key or sign-in (`authFailed`, `AuthFailed`,
  `PermissionDenied`); Problem is a service that cannot be reached or that
  reports a health error; Warning is a reported health warning.
- Up to eleven counters, each only where the service has what it counts:
  downloading (its queue), new today (its imports of today), coming up (its
  releases in the next 30 days), pending (requests waiting for approval, for an
  identity that manages requests) and problems (health errors and warnings; for
  a service with nothing else to count always; otherwise once there are some),
  for Bazarr the movies and the episodes without subtitles (an orange chip with
  an icon and the words while there are some, a green one when there are none),
  and for Prowlarr indexers on, paused and off (green, orange,
  grey chips with an icon and the words) and the queries and grabs of the last
  24 hours (a rolling window), from its indexer and indexer statistics reads. While a counter has not been read it says "Name: loading",
  and a screen reader leaves it out.
- It is one button for a screen reader, read as "Sonarr, Living room,
  Connected, 3 downloading, 2 new today", 120dp high at the least, and it grows
  with the text. Tiles sit side by side by the width (up to four) and in one
  column from 150% text.

Counters come from what Home already reads for the overview (the queue, the
calendar, imports of today, health, pending requests), through the same
providers, so a tile costs no request that the overview does not. Pulling down
reads those again, and not disk space or recent imports, which no tile shows.

Bazarr's two counters are the `total` of a one row read of its wanted movies and
its wanted episodes (`start=0&length=1`), with its status for the versions of
Sonarr and Radarr it reports; a count that could not be read is left out. The
problems counter of Bazarr is its health (`system/health`), a warning each, and
no notification is offered for it. Only when at least one subtitle provider is
throttled (an orange chip with a pause icon) or not working (a red chip with an
error icon) the tile adds "N providers throttled" and "N providers not working",
from a separate read of `GET providers` (#796); with every provider active, or
when that read failed or is more than a minute old, the tile says nothing about providers.

The tile of a Sonarr, Radarr, Lidarr or Readarr instance also counts what is missing, in red with the
missing icon and the words "N missing", only while N is above zero. It is the `totalRecords` of a one row
read of `wanted/missing` (`LibraryCommands.missingCount`, the read that confirms Search all missing), one
read for each instance, independent of every other tile, made when its tile first shows and again when
Home is pulled down, never polled. A read that fails leaves the counter out and adds no error to the tile.
Until it is read the tile says "Missing: loading" and a screen reader leaves it out. The chip is 48 dp high
at the least and wraps at 300% text. The earlier exclusion of this counter is reversed by
`docs/decisions/2026-12-16-service-tiles-missing-count.md`.

On the tile of a Sonarr, Radarr, Lidarr or Readarr instance the queue is not one count. It is split by
`QueueTally`, which uses the rule of the Activity badge (`QueueEffect` and `QueueAlerts`), so the tile,
the badge and the Warning filter of the queue agree: "N downloading" (purple, downloading icon) for
entries that are moving; "N need attention" for the entries `QueueEffect` calls needs attention (failed,
import blocked, stuck, with a warning), red with an error icon when any of them failed or is in error and
otherwise orange with a warning icon; "N waiting" (neutral, clock icon) for entries that are queued,
paused, delayed or waiting to be imported. An entry marked as seen on this device is left out of the
attention count, as the badge leaves it out, and the tile says "N marked as seen" in words. A count of
zero is left out, and a failed, blocked or stuck entry is not counted as downloading. An entry whose status is failed or downloadClientUnavailable but whose tracked state is importing needs attention too (#738), because `QueueEffect.of` treats it as stuck; the Activity badge and the Warning filter agree with the tile. The Warning filter is global (`QueueFilter` has no instance field), so a tap on a pill shows the warnings of every service and the queue can show more rows than the number on the tile. While the queue loads, a library tile shows a purple "Downloading: loading" pill, which was plain text before. A tap on the
tile opens the service; a tap on the attention pill (48 dp high at the least) opens Activity with the
Warning filter on, and a screen reader has the same as an action. The spoken label lists the same counts.
No new read: the queue is the one Home already reads. qBittorrent's tile is unchanged.

qBittorrent's tile counts its torrents from the `server_state` and torrents of the one
`sync/maindata` read the Torrents screen shares, so it costs no request of its own: downloading
(purple), completed or seeding (green), stalled, and paused or stopped (orange) and with an error
(red), the last three only while above zero, and the download and upload speed. Disconnected,
firewalled and low disk space (under 5 GiB) are health warnings, so they turn the tile to Warning
and count as problems. No notification is offered for them.

Seerr's tile reads `request/count` once (and one `take=1` read of the failed requests, which the
count does not have), shared with its page: waiting (orange, clock), approved or processing (purple),
available (green) and declined and failed (red), the orange and red ones only while above zero, all with
words and icons. An account that may not see every request gets the counts of its own requests, from
filtered list reads, not the server-wide numbers. The tile turns amber while an account that manages
requests has requests waiting, and for a server Seerr cannot reach (`serviceErrors`, a health warning for
the accounts that see every request); no notification is offered for it.

Instances of one service each have a tile, named by the instance, not chips
under one tile: two Sonarr servers are two tiles. Hiding and reordering tiles
are not done.

## The Needs attention band

At the top of both views of Home, above the tiles and above Upcoming, one band
collects what needs the user across the services of the active profile. It is
built from what the tiles and the Overview already read (the connection, the
health, the queue, the request counts and the torrent summary) and adds no read
and no write.

- Shown only when there is something: one row for each cause, red or orange from
  `ItemStateColors` (missing red, needs attention orange), each with an icon, the
  words and the service's name. Order: red before orange, then by name, then by
  cause, so it never changes between two runs.
- Causes: Signed out (the key or sign-in refused; opens the instance's settings,
  with the words "Fix sign-in"); Cannot be reached (opens the service page, with
  a Try again button that tests the connection again); health errors (red) and
  health warnings (orange) of one service (open its page, which lists them);
  downloads that need attention (one row for all services, counted with
  `QueueTally`, the same count the Warning filter of Activity shows, and it
  opens Activity with that filter on and every other filter cleared); requests
  waiting for approval (only for an account that manages requests; open the
  service's request list); errored torrents (open the client's page, which
  counts them; the app has no torrent list to filter).
- A signed-out or unreachable service has the one row and none of the others (its
  other answers are old); a service that answers but failed a read has "Could not
  be read" (orange) and keeps the rows of what it did answer.
- At most five rows (two at 150% text and more), then "N more": on the services view it opens the Overview,
  on the Overview it shows the rest, with "Show fewer".
- When there is nothing: one green line with a check icon, "Everything is
  working, read at 12:04", only when every enabled supported service is
  connected and has answered every read. While any connection is being tested or
  any read has not answered it says "Checking your services" and never claims
  that all is well. A disabled service, or one this version does not support, is
  not part of it, and with no such service the band is not there.
- While a read is under way the band keeps its last settled answer for at most 8 seconds, and only against a report with no row (a new row is shown at once; a queue that is outdated counts as not yet read), and says "Checking your services" (not announced) only before the first one; downloads marked as seen in Activity are not counted. A screen reader reads the heading as a live region ("Needs attention: 3
  things") that changes only when the number of rows changes, so a refresh that
  changes nothing says nothing. Each row is one button, read as what is wrong,
  then the service, 48 dp high at the least. At 200% and 300% text the rows wrap.
  The band has no artwork, so it reads the same with artwork off.

## The page of a service

A tile opens `/service/:instanceId`, inside Home (the bottom bar stays, and back
returns to the tiles). The page has the status of the instance as the service
list shows it (with its retry), a list of ways into what the service provides
and the sections of Home for this instance only: Health first (what a notification
about a problem opens), then Coming up, Downloaded today,
Recently added and Active downloads, each there only if the service
provides what it shows.

The ways in follow the instance's capabilities and use the existing screens:
Library, Calendar, Wanted, Queue, History, Search and add, Discover, Subtitles,
Indexer search and Service settings (the form of the instance). A Bazarr page
shows the movies and episodes without subtitles, the Sonarr and Radarr versions
Bazarr reports ("Sonarr not connected" when it reports none) and opens Wanted,
History, Browse and the providers. A Seerr page shows the request counts, a warning while requests wait for an account that manages them, the own quota, and opens Requests, Issues and Discover. A qBittorrent page shows the same counts as its tile in tinted
boxes with words and icons, then the speeds, the limits as numbers only, the connection, the free
space, the totals and the ratio, and opens the Torrents screen; it changes nothing. Those screens
cover the whole profile, not only this instance (the library by kind of item,
Wanted and the queue for every service that has them).

## Marks, and why no logos

The marks are original: a rounded square in an accent colour with the icon of the
service's module, drawn in code (`service_mark.dart`). The accent is the `accent` of
the module's descriptor (core `ModuleDescriptor`, set in each module, so that the
app names no service type). The accents call the services' colours to mind and are
not taken from their logos.

| Service     | Accent  | Glyph             |
|-------------|---------|-------------------|
| Sonarr      | #2E9FC9 | tv_outlined       |
| Radarr      | #E0A300 | movie_outlined    |
| Lidarr      | #0E9A5B | music_note_outlined |
| Readarr     | #A63A3A | menu_book_outlined |
| Prowlarr    | #D9632B | travel_explore_outlined |
| Bazarr      | #6B7280 | subtitles_outlined |
| Seerr       | #7A5BC0 | add_to_queue      |
| qBittorrent | #2F67BA | download_outlined |

Licence findings (checked on GitHub, 2026-12-04):

- Sonarr, Radarr, Lidarr, Readarr, Prowlarr and Bazarr are GPL-3.0; Seerr is
  MIT; qBittorrent is GPL (GitHub reports no single licence for it).
- These licences are of the code. The repositories hold their logos (for
  example `Logo/` in Sonarr and Radarr) without a separate licence for them,
  and none of the repositories grants the use of the logo or the name as a
  mark. The GPL-3.0 text (section 7e) says that it does not grant rights under
  trademark law, which is how the Sonarr licence file mentions trademarks.
- With the licence of the logos unclear, no logo is included, as the project's
  rule is to include nothing whose licence is unclear. If a project states in
  writing that its logo may be used (or a licence for the artwork), a mark can
  be replaced by it, with the notice, in `service_mark.dart`.
