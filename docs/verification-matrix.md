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
| Sonarr | 4.0 | Minimum | Partly verified | Manual check, 2026-12-02 to 03 (UTC), release build of ecf754a on Android 16 (emulator). **On 4.0.0.748** (a stable build of December 2023): connect; wrong API key; series, season, season 0 and episode screens (also in a second time zone); library state labels Missing, Unmonitored and Unreleased; series, season and episode monitoring; search automatically, refresh, rescan; edit of one series; delete with exclusion only, both and neither; add with monitor all and none, series type daily, search now on; calendar; Home with health and disk space. **On 4.0.20.3014**: connect; HTTPS with a self-signed certificate; server stopped and stalled; saved data; series deleted elsewhere; screens and the Specials switch; edit of two series; delete with files only, and of an episode file; add with monitor pilot, series type anime, season folders off, search now off, a tag, and a title held by one of two services; queue, history, blocklist, mark failed, manual import, interactive search and grab; wanted and search for one episode; calendar; Home with health; Bazarr subtitles block; notifications. **On 3.0.10.1567** (below the minimum): the version refusal only. The library's sort and filters ran on 4.0.20.3014 and 4.0.0.748 together. Absolute episode numbers (anime) and air dates (daily series) are tested against the recorded responses of 4.0.20.3014, 4.0.0.748 and 5.0.0.3041 (the contract fixtures of all three are in the repository), and were not looked at on a real server's screens. The queue entries show them only where the server sends the episode with the queue, which the recording of 4.0.20.3014 does and those of 4.0.0.748 and 5.0.0.3041 (made before the app asked) do not show. Each check with its version, and what was not run: [Sonarr section](release-checks.md#sonarr-against-real-servers-t082). Widget tests only, no device and no TalkBack: tap target, label, contrast and layout checks at 200% text on 320 dp over the 4.0.20.3014 fixtures for the series, season and episode screens, and on the shared screens (library, add, search, calendar, wanted, queue, history, blocklist, manual import, interactive search, subtitles block, settings) with fake modules; [details](release-checks.md#widget-level-accessibility-checks-on-the-sonarr-screens-t159-sonarr-part) |
| Sonarr | 5 beta, through its v3-compatible interface | Best effort | Partly verified | Manual check, 2026-12-03 (UTC), same build, against Sonarr 5.0.0.3041 (develop): connect (version note shown), library (state labels Missing, Unmonitored and Partly downloaded), series screen, edit (series type), add. Nothing else was run on it. Widget tests only, no device and no TalkBack: the series, season and episode screens over the 5.0.0.3041 fixtures at 200% text on 320 dp, with tap target, label, contrast and layout checks |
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

Every evidence claim names the version it ran on, so that a reader can trace it to the Versions
column of the table in the release checks. A claim without a version, or one that joins versions
that were not all checked, is not evidence.
