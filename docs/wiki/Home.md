# arr-client wiki

arr-client is a free, open-source Android client for the *arr services you host yourself.

## Installing

The latest pre-release,
[v0.9.0-beta.1](https://github.com/arr-client/arr-client/releases/tag/v0.9.0-beta.1), can be
installed from its release page; most phones need the `arm64-v8a` APK. It is not on any app store.
These guides describe `main`, which is ahead of the pre-release. The
[release notes](https://github.com/arr-client/arr-client/blob/main/docs/release-notes/v0.9.0-beta.1.md)
say what it holds and what was checked. You can also
[build the app from source](https://github.com/arr-client/arr-client#build-from-source).

## The Home screen

Home opens on a band, **Needs attention**, above the service tiles and above the Overview. It is there only when something needs you, with one row for each cause, red or orange, each with an icon and words:

- a service that cannot be reached (with **Try again**) or that is signed out (**Fix sign-in** opens its settings), which is shown as one or the other and never as a service with errors;
- the health errors and the health warnings of a service, which open its page;
- downloads that failed or are stuck, counted as the Activity queue counts them, for all services in one row that opens the queue with the Warning filter on;
- requests waiting for approval, for an account that may approve them, which open the requests of that service;
- torrents a client reports with an error, which open the client's page.

Rows are ordered red before orange, then by name. The band shows five rows and a button, "N more", that opens the Overview, where it shows the rest. A service the app could not read is a row that says so; it is never counted as all clear. When nothing needs you the band is one green line, "Everything is working", with the time of the last read, and only once every service has answered; while the first read runs it says "Checking your services". A service that is turned off is left out. The band reads only what the tiles already read and changes nothing on any server.

## Guides

- [Getting started](Getting-started): add a service, profiles, HTTP and HTTPS, certificates
- [The Sonarr page](The-Sonarr-page): on air now and next, downloading, new, the week, a series,
  episode files, rename, server commands, import, statistics and status
- [The Radarr page](The-Radarr-page): the dashboard, the movie library and a movie, statistics, server commands, status, import, import lists, rename, health, disks, tasks, updates and events
- [The Lidarr page](The-Lidarr-page): the rows of new and coming albums, downloading, missing, and how old or failed data reads
- [Finding and adding titles](Finding-and-adding-titles)
- [Wanted](Wanted)
- [Discover shows and movies](Discover-shows) (Sonarr and Radarr, with Seerr)
- [The calendar](Calendar)
- [The queue and downloads](Queue-and-downloads), including manual import
- [History and blocklist](History-and-blocklist)
- [Requests](Requests) (Seerr)
- [Subtitles](Subtitles) (Bazarr)
- [Indexer search](Indexer-search) (Prowlarr)
- [Torrents](Torrents) (qBittorrent, read only)
- [Music and books](Music-and-books) (Lidarr, Readarr)
- [Notifications](Notifications)
- [Export and import](Export-and-import)
- [Tablets and wide screens](Tablets-and-wide-screens)
- [Settings](Settings)

The detailed pages are in the repository:
[connections](https://github.com/arr-client/arr-client/blob/main/docs/user/connections.md),
[reverse proxies](https://github.com/arr-client/arr-client/blob/main/docs/user/reverse-proxies.md),
[certificates](https://github.com/arr-client/arr-client/blob/main/docs/user/certificates.md),
[notifications](https://github.com/arr-client/arr-client/blob/main/docs/user/notifications.md) and
[supported versions](https://github.com/arr-client/arr-client/blob/main/docs/user/supported-versions.md).

## Project

- [Contributing](Contributing)
- [Roadmap](Roadmap)
- [Coding standards](https://github.com/arr-client/arr-client/blob/main/docs/standards/coding-standards.md)

Wiki pages are edited by pull request to `docs/wiki/` in the main repository. Direct edits here are
overwritten.
