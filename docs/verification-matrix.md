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

The dev stack (`tool/devstack/`) runs only current versions (except the `qbittorrent-4` profile, which
adds qBittorrent 4.4.5) and cannot exercise download scenarios by itself, so a check against it does
not cover an older version or anything that needs a download
([quickstart](../specs/001-arr-companion-app/quickstart.md), Limits of the dev stack).

| Service | Version | Level | Status | Evidence |
|---|---|---|---|---|
| Sonarr | 4.0 | Minimum | Partly verified | Manual check, 2026-12-02 to 03 (UTC), release build of ecf754a on Android 16 (emulator). **On 4.0.0.748** (a stable build of December 2023): connect; wrong API key; series, season, season 0 and episode screens (also in a second time zone); library state labels Missing, Unmonitored and Unreleased; series, season and episode monitoring; search automatically, refresh, rescan; edit of one series; delete with exclusion only, both and neither; add with monitor all and none, series type daily, search now on; calendar; Home with health and disk space. **On 4.0.20.3014**: connect; HTTPS with a self-signed certificate; server stopped and stalled; saved data; series deleted elsewhere; screens and the Specials switch; edit of two series; delete with files only, and of an episode file; add with monitor pilot, series type anime, season folders off, search now off, a tag, and a title held by one of two services; queue, history, blocklist, mark failed, manual import, interactive search and grab; wanted and search for one episode; calendar; Home with health; Bazarr subtitles block; notifications. **On 3.0.10.1567** (below the minimum): the version refusal only. The library's sort and filters ran on 4.0.20.3014 and 4.0.0.748 together. **Round 2, 2026-12-03 (UTC), release build of 6f1000b on Android 16, with qBittorrent 4.4.5, on 4.0.0.748**: queue, queue entry, manual import, history, mark failed, blocklist and its removal, remove from the queue (four at once), interactive search of an episode, grab of a rejected release; a series added with a second root folder, a second quality profile, a tag and monitor pilot; a series deleted; combined library filters; time zones Pacific/Pago_Pago, Asia/Kathmandu, Pacific/Chatham and Pacific/Kiritimati; notifications for an import, a failed download and a health problem; a service behind a proxy with a login page, with a custom header, and with basic authentication and a header; the subtitles block, synchronize and delete with Bazarr 1.5.3 (search was sent, no provider was reachable). **Finding: [#196](https://github.com/arr-client/arr-client/issues/196), an episode with a file shows no file and no delete button on 4.0.0.748, because its GET episode ignores includeEpisodeFile; open, so this row stays partly verified.** Contract fixtures and tests: 4.0.20.3014, 4.0.0.748 and 5.0.0.3041 ([#186](https://github.com/arr-client/arr-client/issues/186)). Still not run on this row: a real download of real media, a subtitle found and downloaded from a real provider, a physical device or other Android versions, 200% text and TalkBack on the season, episode and subtitles screens, concurrent edits, a library of hundreds. Each check with its version, and what was not run: [Sonarr section](release-checks.md#sonarr-against-real-servers-t082) |
| Sonarr | 5 beta, through its v3-compatible interface | Best effort | Partly verified | Manual check, 2026-12-03 (UTC), same build, against Sonarr 5.0.0.3041 (develop): connect (version note shown), library (state labels Missing, Unmonitored and Partly downloaded), series screen, edit (series type), add. **Round 2, 2026-12-03 (UTC), release build of 6f1000b on Android 16, with qBittorrent 4.4.5, on 5.0.0.3041**: queue, manual import, history, mark failed, blocklist and its removal, remove from the queue with block, interactive search of a season and a grab, search automatically for a series, season and episode screens, season and episode monitoring, refresh, rescan, delete of an episode file and of a series, an edit of quality profile, series type and tag with every other field of the series unchanged (including `translations` and `seasonTypes`), calendar, wanted, Home with health, notifications for an import, a failed download and a health problem; a saved HTTPS service, a changed certificate, a certificate from an imported private authority, behind a proxy with a login page and with a custom header; the subtitles block, synchronize and delete with Bazarr 1.6.2 (search was sent, no provider was reachable). Not run: search automatically for one episode or season, and the items listed in the release checks under "Not run in round 2" |
| Radarr | 5.6 | Minimum | Unverified | None |
| Lidarr | 2.0 | Minimum | Unverified | None |
| Readarr | 0.4 | Minimum | Unverified | None |
| Bookshelf (API-compatible fork of Readarr) | Not specified | Best effort | Unverified | None |
| Prowlarr | 1.0 | Minimum | Unverified | None |
| Bazarr | 1.5 | Minimum | Unverified | None |
| Seerr | 3.0 | Minimum | Unverified | None |
| Overseerr | 1.34+ | Best effort | Unverified | None |
| Jellyseerr | 2.x | Best effort | Unverified | None |
| qBittorrent | 4.4 | Minimum | Partly verified | Manual check, 2026-12-03 (UTC), release build of 6f1000b on Android 16 (emulator), against qBittorrent 4.4.5 (`4.4.5-r3-ls230`, the dev stack's `qbittorrent-4` profile): added with user name and password ("Connected to qBittorrent 4.4.5"), and its progress shown beside a Sonarr 4.0.0.748 and a Sonarr 5.0.0.3041 queue entry ("qBittorrent: 100% · Downloaded"); while it was stopped, the queue rows showed Sonarr's own "Download client unavailable" (the app's qBittorrent notice was not looked at). Not run: an API key (4.4 has none), basic authentication in front of it, a download that really downloads, the app's own actions on it (it is only read), and the other 4.x versions |

## Recording a result

Change a row's status only when you can name the evidence: the fixture set and the tests that pass
against it, or a manual check with its date, the exact service version and what was checked. Keep
keys, passwords, host names and personal data out of the record.

Every evidence claim names the version it ran on, so that a reader can trace it to the Versions
column of the table in the release checks. A claim without a version, or one that joins versions
that were not all checked, is not evidence.
