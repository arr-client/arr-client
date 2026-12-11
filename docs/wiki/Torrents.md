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
Everything comes from the same read as the Torrents screen, so it costs no extra request.

## The board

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

- The chips at the top count the torrents (All, Downloading, Completed, Paused or stopped, Stalled,
  Error) and filter by one of them.
- **Sort by** name, added (newest first), progress, speed and size (largest first).
- The name box ignores case and accents.
- Category and tag choices appear when qBittorrent has any.
- The sort and the filters are kept for the next visit. The text in the name box is not.
- Pull down, or **Refresh**, to read again. After the first read only what changed is fetched. If
  qBittorrent cannot be reached, the last list stays with its age and a **Retry** button.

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

## What it does not show

Tracker addresses, magnet links and the folders and file paths of a torrent are never read, because
they can carry a passkey or a name. A torrent's files and trackers have no screen yet.

## Limits

A qBittorrent with about 40000 torrents or more answers too much for the first read, and the app says
the answer could not be read. The screen was tested with 100000 torrents in the app's own tests.
