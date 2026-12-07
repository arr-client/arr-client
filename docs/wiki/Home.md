# arr-client wiki

arr-client is a free, open-source Android client for the *arr services you host yourself.

## Installing

A first beta, [v0.1.0-beta.1](https://github.com/arr-client/arr-client/releases/tag/v0.1.0-beta.1),
can be installed from its release page; most phones need the `arm64-v8a` APK. It is not on any app
store. These guides describe `main`, which has more than the beta: the beta has, among other things,
no notification settings, no Lidarr or Readarr, no export or import, no request or issue management
and no linking of Bazarr to your services. Its release notes do not list every difference. You can also
[build the app from source](https://github.com/arr-client/arr-client#build-from-source).

**Warning for the beta: check the download before you confirm a manual import.** The beta only says
that a file may be replaced. Radarr and Sonarr delete the replaced file with its subtitles and other
extra files (for good unless the server has a recycle bin), may remove the whole download, files you
did not choose included, and may delete the download folder past the recycle bin.

## Guides

- [Getting started](Getting-started): add a service, profiles, HTTP and HTTPS, certificates
- [The Sonarr page](The-Sonarr-page): on air now and next, downloading, new, the week, a series,
  episode files, rename, server commands, import, statistics and status
- [The Radarr page](The-Radarr-page): the dashboard, the movie library and a movie, statistics, server commands, status, import, import lists, rename, health, disks, tasks, updates and events
- [Finding and adding titles](Finding-and-adding-titles)
- [Wanted](Wanted)
- [Discover shows and movies](Discover-shows) (Sonarr and Radarr, with Seerr)
- [The calendar](Calendar)
- [The queue and downloads](Queue-and-downloads), including manual import
- [History and blocklist](History-and-blocklist)
- [Requests](Requests) (Seerr)
- [Subtitles](Subtitles) (Bazarr)
- [Indexer search](Indexer-search) (Prowlarr)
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
