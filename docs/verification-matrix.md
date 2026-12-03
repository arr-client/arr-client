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
| Sonarr | 4.0 | Minimum | Partly verified | Manual check, 2026-12-02 to 03, release build of ecf754a on Android 16 (emulator), against Sonarr 4.0.0.748 (a stable build of December 2023) and 4.0.20.3014. Library, series, season and episode screens, monitoring, refresh, rescan, edit, delete, add, wanted, calendar, health, disk space, failure modes: on 4.0.0.748. Queue, history, blocklist, manual import, interactive search and grab, notifications: on 4.0.20.3014 only. The contract fixtures are from 4.0.20.3014 only. What was not run: [Sonarr section](release-checks.md#sonarr-against-real-servers-t082) |
| Sonarr | 5 beta, through its v3-compatible interface | Best effort | Partly verified | Manual check, 2026-12-03, same build, against Sonarr 5.0.0.3041 (develop): connect (version note shown), library, series screen, edit (series type), add. Nothing else was run on it |
| Radarr | 5.6 | Minimum | Unverified | None |
| Lidarr | 2.0 | Minimum | Unverified | None |
| Readarr | 0.4 | Minimum | Unverified | None |
| Bookshelf (API-compatible fork of Readarr) | Not specified | Best effort | Unverified | None |
| Prowlarr | 1.0 | Minimum | Unverified | None |
| Bazarr | 1.5 | Minimum | Unverified | None |
| Seerr | 3.0 | Minimum | Unverified | None |
| Overseerr | 1.34+ | Best effort | Unverified | None |
| Jellyseerr | 2.x | Best effort | Unverified | None |
| qBittorrent | 4.4 | Minimum | Unverified | None |

## Recording a result

Change a row's status only when you can name the evidence: the fixture set and the tests that pass
against it, or a manual check with its date, the exact service version and what was checked. Keep
keys, passwords, host names and personal data out of the record.
