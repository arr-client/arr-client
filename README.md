# arr-client

A free, open-source mobile client for the *arr apps you host yourself. Android first, built with
Flutter, GPL-3.0.

> **Status: beta, in active development.** The latest pre-release is
> [v0.9.0-beta.1](https://github.com/arr-client/arr-client/releases/tag/v0.9.0-beta.1); most phones
> need the `arm64-v8a` APK. It is not on any app store. The work goes one service at a time: Sonarr
> first, then Radarr and Lidarr, now Readarr, then the others. The guides under
> [Using the app](#using-the-app) describe `main`, which is ahead of the beta.
>
> **What is checked, and what is not.** Sonarr is the only verified service, and that check covers
> what v0.2.0-beta.1 could do. The Sonarr screens added in v0.3.0-beta.1 and the Radarr screens
> added in v0.4.0-beta.1 have not been run on a phone or on a release build; the new Radarr
> requests were run as adapters against Radarr 5.6.0.8846 and 7.0.3.10918. Lidarr was checked
> against 2.0.7.3849 and 3.1.6.5079 in three rounds, the last (on `main`, 2026-12-10) as adapters only
> with no screen, and a release build on an Android 36 emulator showed most screens against
> 3.1.6.5079 and a few against 2.0.7.3849 in the second round. The import existing artists and import
> lists screens were not in that build, work merged after it was not run on the emulator, and no
> Lidarr screen has been run on a phone. Readarr 0.4.18.2805 and Bookshelf 0.4.21.182 were run
> as adapters only, in containers, with no screen on an emulator or a phone. Prowlarr 3.1.0.5799 and 1.17.2.4511 were run the same way, and
> the same. Bazarr 1.6.2 and 1.5.0 were run the same way,
> with a local subtitle provider only: no real provider was reached, so no search on a provider's site
> was seen. qBittorrent 4.4.3.1 to 5.3.1 (six versions) were run the same way (the app's code without a screen, against throwaway servers, with no
> download from a peer). Radarr, Lidarr, Readarr, Bookshelf,
> Prowlarr, Bazarr and qBittorrent are partly verified. Seerr 3.5.2 and Jellyseerr 2.7.3 are also partly verified, from one round of the app's
> requests against real servers (Overseerr is not: it was only probed), with no Seerr screen run on a phone or an emulator.
>
> **In v0.9.0-beta.1**, beyond the Lidarr checks above (minimum Lidarr 2.0.7): the app sends no change to a Lidarr artist or a Readarr author
> while the server refreshes it, and a manual import warns before it is sent and reports after when files were lost, but Lidarr and
> Readarr can still lose them; Readarr itself is only partly verified, as adapters. Bazarr can take an uploaded subtitle file (sent to Bazarr
> 1.6.2 and 1.5.0 with `curl`, no real subtitle provider, not run on a device). A dialog offers the app's settings when the local network
> permission stays denied (not tested on a device). qBittorrent is read only and has a Torrents board, a torrent screen, a service page and Home
> tile, and a Status page with versions and a redacted log; its requests were run through the app's adapters on the six versions, but no qBittorrent
> screen was run on a phone or an emulator. The release also has Seerr work (a title page, request states, Quick Connect), a graphic service picker, a Needs
> attention band on Home and covers and Missing shelves on several services. No new screen of this release was run on a phone. Try anything that deletes,
> renames, retags, changes an edition or imports on a library you can lose first. The
> [release notes](docs/release-notes/v0.9.0-beta.1.md) and the
> [verification matrix](docs/verification-matrix.md) have the details.

arr-client is for **using** your services, not configuring them. Add each service with its address
and token, test it, and go. It needs Android 8.0 or later.

## Using the app

- [Connecting your services](docs/user/connections.md): addresses, sign-in, HTTP and HTTPS, the local
  network permission, test results, export and import
- [Reverse proxies](docs/user/reverse-proxies.md): sub-paths, basic authentication, headers, login
  pages
- [Certificates](docs/user/certificates.md): self-signed certificates and your own authority
- [Notifications](docs/user/notifications.md): what you can be told about, and the delivery limits
- [Supported versions](docs/user/supported-versions.md): minimum versions and what is verified

## Services

| Area | Services | Status |
|---|---|---|
| Libraries | Sonarr | Verified (4.0, and 5 beta best effort) |
| Libraries | Radarr | Partly verified (5.6 to 7.0) |
| Libraries | Lidarr | Partly verified (2.0.7 to 3.1) |
| Libraries | Readarr (and Bookshelf) | Partly verified (0.4.18 and Bookshelf 0.4.21) |
| Requests | Seerr (Overseerr and Jellyseerr best effort) | Partly verified (Seerr 3.5.2 and Jellyseerr 2.7.3; Overseerr unverified) |
| Search | Prowlarr | Partly verified (1.17 to 3.1) |
| Subtitles | Bazarr | Partly verified (1.5 to 1.6) |
| Real download progress (read only) | qBittorrent | Partly verified (4.4 to 5.3) |

Minimum versions are in [Supported versions](docs/user/supported-versions.md).

## What it does

- **A page for each service**, chosen on Home: for Sonarr, what is on air now and next, what is
  downloading, what is new and the week ahead; for Radarr, upcoming releases, counts and what needs
  attention.
- **Library**: posters and artwork, colours by state (missing, downloading, downloaded), sort,
  filters and a handle that jumps through a long list.
- **Series and movies**: seasons, episodes and files, monitoring, edit one or several at once,
  delete, and the server's own rename with a preview.
- **Find and add**: search by title or id, every add option, import existing series and movies, and
  Discover shelves with a Request button when the profile has a Seerr service.
- **Calendar**: a month with status markers and a week laid out as a TV guide.
- **Activity**: queue, history, blocklist, manual import and interactive search with the server's
  rejections shown.
- **Wanted**, **statistics**, server status, scheduled tasks and health.
- **Notifications** made by the phone itself, without any third-party server.
- **Profiles** you can switch between, with export and import.

HTTP and HTTPS both work; an address typed without either is taken as HTTPS. Self-signed
certificates, your own authority, reverse proxies, basic authentication and custom headers are
supported.

## What it does not do

- It never moves files and never edits the path or root folder of something already in your library.
- It does not update, restart or shut down your servers.
- qBittorrent is only read. The app changes nothing in it.

No analytics, no ads, no project-run servers.

## Build from source

With the [development environment](CONTRIBUTING.md#development-environment) set up:

```sh
flutter pub get
cd apps/arr_client
flutter build apk --debug    # build/app/outputs/flutter-apk/app-debug.apk
flutter run                  # with an Android device or emulator connected
```

Release builds that you make yourself are unsigned unless you give them a key. See
[Build, run and check](CONTRIBUTING.md#build-run-and-check) for the checks, release builds and
setting up an emulator.

## Documents

- [Specification](specs/001-arr-companion-app/spec.md): what it does
- [Plan](specs/001-arr-companion-app/plan.md): how it is built
- [Tasks](specs/001-arr-companion-app/tasks.md): the work, in order
- [Constitution](.specify/memory/constitution.md): rules every change follows
- [Verification matrix](docs/verification-matrix.md) and [release checks](docs/release-checks.md):
  what has been checked, on which versions
- [Release notes](docs/release-notes/): what each pre-release holds
- [Design](docs/design/discovery-first.md): the look the app is going for, discovery first, and
  [what happens to every alert](docs/design/alert-inventory.md); the earlier
  [TV guide direction](docs/design/sonarr-ux-direction.md)
- [Wiki](https://github.com/arr-client/arr-client/wiki): guides

## Get involved

Each service is its own module, so you can add or improve one without learning the others. Start
with [CONTRIBUTING.md](CONTRIBUTING.md). Questions and ideas go in
[Discussions](https://github.com/arr-client/arr-client/discussions).

## Disclaimer

arr-client is an independent community project. It is not affiliated with or endorsed by Sonarr,
Radarr, Lidarr, Readarr, Prowlarr, Bazarr, Seerr or qBittorrent.

## License

[GPL-3.0](LICENSE). The Spec Kit templates, scripts and `speckit-*` skills in `.specify/` and `.claude/` are from
[GitHub Spec Kit](https://github.com/github/spec-kit), under its [MIT license](.specify/LICENSE). The Flutter and Dart skills are from
[flutter/skills](https://github.com/flutter/skills), under its
[BSD-3-Clause license](.claude/skills/LICENSE-flutter-skills).
