# Supported versions

## The app

Android 8.0 or later. There is no iOS, desktop or web version.

## Services

The minimums below are what the app enforces and aims to support. **No version is fully verified
yet.** The [verification matrix](../verification-matrix.md), which records what has been checked,
marks Sonarr partly verified and every other row unverified.

| Service | Minimum | Newer-version notice above | Status |
|---|---|---|---|
| Sonarr | 4.0 | 4.0.20.3014 | Partly verified |
| Radarr | 5.6 | 7.0.3.10918 | Unverified |
| Lidarr | 2.0 | 3.1.6.5079 | Unverified |
| Readarr | 0.4 | 0.4.21.182 | Unverified |
| Prowlarr | 1.0 | 3.1.0.5799 | Unverified |
| Bazarr | 1.5 | 1.6.2 | Unverified |
| Seerr | 3.0 | 3.5.2 | Unverified |
| qBittorrent | 4.4 | 5.3.1 | Unverified |

Best effort, which means they are meant to work but are not promised:

| Service | Versions | Newer-version notice above | Status |
|---|---|---|---|
| Sonarr 5 beta, through its v3-compatible interface | 5 | 4.0.20.3014 | Partly verified |
| Bookshelf, a fork of Readarr with the same API (add it as Readarr) | Not specified | As Readarr | Unverified |
| Overseerr (add it as Seerr) | 1.34 and later | 1.35.0 | Unverified |
| Jellyseerr (add it as Seerr) | 2.x | 2.7.3 | Unverified |

- A server **older** than the minimum is reported as **Server version not supported**. If you save it
  anyway, the app offers nothing from it until it is updated.
- A server **newer** than the version in the third column works as usual, with a notice. A
  development build of Seerr counts as newer.
- Readarr is retired and archived by its authors. Other successors than Bookshelf are not claimed.
- qBittorrent is only read, for download progress. The app changes nothing in it.

SABnzbd, NZBGet, Transmission, Deluge and media servers such as Jellyfin and Plex are not supported
as services.

## What has been checked

The [release checks](../release-checks.md) record what was tried on a release build, and what was
not. In short, for the run around v0.1.0-beta.1: it used an emulator (Android 17) with Radarr 7.0.3,
Sonarr 4.0.20 and qBittorrent 5.3.1. Cleartext HTTP, a self-signed certificate (accepting it, and a
changed one) and the local network permission were among what passed. Not checked there: a physical
phone, other Android versions, a publicly trusted or imported-authority certificate on a service,
basic authentication, custom headers, redirects and login pages. Some of those are covered by
automated tests; read the page for the details.

A later run, on 2026-12-02 and 03 (UTC), checked Sonarr alone, on one emulator (Android 16). By version:

- **Sonarr 4.0.0.748:** connecting; a wrong API key; the series, season and episode screens;
  monitoring; search, refresh and rescan; the library's state labels (missing, unmonitored, unreleased); editing and deleting a series; adding a series; the
  calendar; health and disk space on Home.
- **Sonarr 4.0.20.3014:** connecting, also over HTTPS with a self-signed certificate; a stopped and a
  stalled server; a series deleted elsewhere; the screens (in GMT only); the library's state labels (including downloading); searching automatically; editing two series at once; deleting a
  series and an episode file; adding a series; the download queue, history, blocklist, manual import,
  interactive search and grab; the wanted list; the calendar; health; the Bazarr subtitles block;
  notifications.
- **Sonarr 3.0.10.1567:** only that the app refuses it as too old.
- **Sonarr 5.0.0.3041** (a development build): connecting, the library (labels missing, unmonitored and partly downloaded), one series, an edit of its
  type and adding a series.

The library's sorting and filters ran on 4.0.20.3014 and 4.0.0.748 together. Not covered: a real
download or import, subtitle actions through Bazarr, a physical phone, and the downloads, queue and
notifications on 4.0.0.748 and 5.0.0.3041, among other things. Each check with its version is in the
[release checks](../release-checks.md#sonarr-against-real-servers-t082).

Those are partial checks. "Partly verified" means only that: no row above is fully verified.
