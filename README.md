# arr-client

A free, open-source mobile client for the *arr apps you host yourself. Android first, built with
Flutter, GPL-3.0.

> **Status: early development.** A first beta,
> [v0.1.0-beta.1](https://github.com/arr-client/arr-client/releases/tag/v0.1.0-beta.1), can be
> installed; most phones need the `arm64-v8a` APK. The guides under [Using the app](#using-the-app)
> describe `main`, not the beta: the beta has, among other things, no notification settings, no
> Lidarr or Readarr and no export or import. Its release notes do not list every difference. This is
> a good time to join.
>
> **Warning for the beta: check the download before you confirm a manual import.** The beta only says
> that a file may be replaced. Radarr and Sonarr delete the replaced file with its subtitles and
> other extra files (for good unless the server has a recycle bin), may remove the whole download,
> files you did not choose included, and may delete the download folder past the recycle bin.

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

## Planned for 1.0

| Area | Services |
|---|---|
| Libraries | Sonarr, Radarr, Lidarr, Readarr (and Bookshelf) |
| Requests | Seerr (Overseerr and Jellyseerr best effort) |
| Search and subtitles | Prowlarr, Bazarr |
| Real download progress (read only) | qBittorrent |

Browse and search, add titles, handle the queue, pick releases, calendar, notifications without
any third-party server, and switchable profiles. HTTP and HTTPS both work; an address typed without
either is taken as HTTPS.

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
