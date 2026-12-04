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

## How Sonarr series are numbered

Sonarr names an episode by its season and episode, and some series by more:

- A series of type **anime** has an absolute number for each episode, which releases and fans use
  (the 105th episode). The app shows it after the season and episode, as in "Season 1, episode 13
  · absolute 1", and as "S01E13 · absolute 1" in lists of wanted episodes. It is on the episode and
  season screens, in the history of a series, in the wanted list, in manual import, in the
  calendar, on the rows of the download queue, where it stands above the state of the entry, and on the rows of the History tab of Activity, where it stands above the release's name. In an interactive search, a release that Sonarr parsed to absolute numbers says so
  ("Numbered season 1, episodes 5, 6, absolute 105, 106"). The two numberings can differ: in
  Cowboy Bebop, season 1 episode 13 is absolute 1.
- A series of type **daily** is named by the day each episode aired, as Sonarr's own screens do.
  The app puts the date first and keeps the season and episode after it.
- Any other series is shown as before, by season and episode.
- A queue row keeps the release's name as its title. The line with the numbering is there only
  when the server sends the episode with the queue, which the app asks for; a server that does not
  (not checked on 4.0.0.748 and 5.0.0.3041) leaves the row with the release's name alone.
- A row of the Activity history is the same: the release's name stays, and the line with the
  numbering is there only when the server sends the episode with the history, which the app asks
  for on that screen alone. An event without an episode keeps the release's name alone.
- A daily episode's day is the day where the network is, so it can differ from the day of the same
  airing in your time zone, which the calendar uses. The screens that show the day do not also show
  the airing's own date.

These come from what Sonarr sends with the episodes, so the app asks for nothing more. The numbers
that a scene uses and that differ from the above are not shown.
