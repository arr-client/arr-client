# Verification matrix

Which service versions have been checked. The rows come from Supported Services in the
[spec](../specs/001-arr-companion-app/spec.md), which holds the notes on each service.

A row counts as supported only once a passing fixture set or a recorded manual check exists for it
(constitution principle V, [constitution](../.specify/memory/constitution.md)). Until then it is
**unverified**, whether it is a minimum or best effort.

**Partly verified** means a recorded manual check exists, with its date, exact versions and
evidence, but it did not cover everything the row's service does: the evidence column lists what
ran, and the release checks list what did not. A partly verified row is **not** yet supported in the
sense above, and it stays partly verified while any of the listed not-run items remain. It becomes
verified only when a later record names the evidence for those items, or states that they are out of
scope for that row.

The dev stack (`tool/devstack/`) runs only current versions and cannot exercise download scenarios, so
a check against it does not cover an older version or anything that needs a download
([quickstart](../specs/001-arr-companion-app/quickstart.md), Limits of the dev stack).

| Service | Version | Level | Status | Evidence |
|---|---|---|---|---|
| Sonarr | 4.0 | Minimum | Partly verified | Manual check, 2026-12-02 to 03 (UTC), release build of ecf754a on Android 16 (emulator). **On 4.0.0.748** (a stable build of December 2023): connect; wrong API key; series, season, season 0 and episode screens (also in a second time zone); library state labels Missing, Unmonitored and Unreleased; series, season and episode monitoring; search automatically, refresh, rescan; edit of one series; delete with exclusion only, both and neither; add with monitor all and none, series type daily, search now on; calendar; Home with health and disk space. **On 4.0.20.3014**: connect; HTTPS with a self-signed certificate; server stopped and stalled; saved data; series deleted elsewhere; screens and the Specials switch; edit of two series; delete with files only, and of an episode file; add with monitor pilot, series type anime, season folders off, search now off, a tag, and a title held by one of two services; queue, history, blocklist, mark failed, manual import, interactive search and grab; wanted and search for one episode; calendar; Home with health; Bazarr subtitles block; notifications. **On 3.0.10.1567** (below the minimum): the version refusal only. The library's sort and filters ran on 4.0.20.3014 and 4.0.0.748 together. The contract fixtures are from 4.0.20.3014 only. Each check with its version, and what was not run: [Sonarr section](release-checks.md#sonarr-against-real-servers-t082). **Round 3, 2026-12-03 (UTC), release build of a0026bb, Android 16 emulator, qBittorrent 4.4.5, on 4.0.0.748:** interactive search of a season; automatic search of a season and of an episode, each grabbed, downloaded by qBittorrent and imported (a real generated video); queue progress, "Imported" notifications, history, library state "Downloaded"; concurrent edits; restart and a changed API key; slow, stalled and cut answers; 500 and 1500 series (library, filters, sort, scrolling, memory, Home); update from v0.1.0-beta.1 with services, profiles and theme kept. Not reachable on 4.0.0.748: deleting an episode file ([#196](https://github.com/arr-client/arr-client/issues/196)). Still open: [#196](https://github.com/arr-client/arr-client/issues/196), [#185](https://github.com/arr-client/arr-client/issues/185), [#206](https://github.com/arr-client/arr-client/issues/206), [#207](https://github.com/arr-client/arr-client/issues/207), [#208](https://github.com/arr-client/arr-client/issues/208), [#209](https://github.com/arr-client/arr-client/issues/209). Out of scope for a check without a person: a physical phone, TalkBack, real subtitle providers. What round 3 did not run: [list](release-checks.md#not-run-in-round-3) |
| Sonarr | 5 beta, through its v3-compatible interface | Best effort | Partly verified | Manual check, 2026-12-03 (UTC), same build, against Sonarr 5.0.0.3041 (develop): connect (version note shown), library (state labels Missing, Unmonitored and Partly downloaded), series screen, edit (series type), add. **Round 3, 2026-12-03 (UTC), release build of a0026bb, qBittorrent 4.4.5, on 5.0.0.3041:** automatic search of a season and of an episode, each grabbed, downloaded and imported; the queue with the finished pack's other rows "Import blocked"; library state "Partly downloaded"; deleting an episode file (file and record gone). Not run on it: interactive search, calendar, wanted, health, notifications, restart and failure cases, and the rest of the list in [round 3](release-checks.md#not-run-in-round-3) |
| Radarr | 5.6 | Minimum | Unverified | None |
| Lidarr | 2.0 | Minimum | Unverified | None |
| Readarr | 0.4 | Minimum | Unverified | None |
| Bookshelf (API-compatible fork of Readarr) | Not specified | Best effort | Unverified | None |
| Prowlarr | 1.0 | Minimum | Unverified | None |
| Bazarr | 1.5 | Minimum | Unverified | None |
| Seerr | 3.0 | Minimum | Unverified | None |
| Overseerr | 1.34+ | Best effort | Unverified | None |
| Jellyseerr | 2.x | Best effort | Unverified | None |
| qBittorrent | 4.4 | Minimum | Partly verified | Manual check, 2026-12-03 (UTC), release build of a0026bb on Android 16 (emulator), **on 4.4.5** (`4.4.5-r3-ls230`): added with user name and password ("Connected to qBittorrent 4.4.5", also kept over an update from v0.1.0-beta.1); its percentage, speed and remaining time shown under queue rows of Sonarr 4.0.0.748 for a real download of about 7 MiB. Not run: other 4.4 builds, 4.5 and 4.6, a stalled, paused or failed torrent, an address that fails the host-header check ([release checks](release-checks.md#sonarr-round-3-searches-a-real-download-scale-failures-update)) |

## Recording a result

Change a row's status only when you can name the evidence: the fixture set and the tests that pass
against it, or a manual check with its date, the exact service version and what was checked. Keep
keys, passwords, host names and personal data out of the record.

Every evidence claim names the version it ran on, so that a reader can trace it to the Versions
column of the table in the release checks. A claim without a version, or one that joins versions
that were not all checked, is not evidence.
