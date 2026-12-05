# Decisions

| Date | Decision |
|---|---|
| 2026-11-26 | Project name `arr-client`, repository `arr-client/arr-client`, licence GPL-3.0 |
| 2026-11-26 | Android application id `io.github.arrclient.app` |
| 2026-11-26 | An address typed without a scheme means `https://` |
| 2026-11-26 | A certificate that validates normally is accepted; the user may accept one that does not |
| 2026-11-26 | Public artwork is loaded from wherever a service points, redirects included, when the setting is on |
| 2026-11-26 | The calendar and Home "Coming up" show monitored items only |
| 2026-11-26 | Adding an album of a new artist behaves as Lidarr does, and the add screen says the search starts after the artist is scanned (T122) |
| 2026-11-26 | Application id `io.github.arrclient.app` confirmed; register it for Android developer verification before the first pre-release |
| 2026-11-26 | The first pre-release follows the release gate (T081) and a test by the owner on a phone |
| 2026-11-26 | Android signing key created; its secrets are in the repository's `release` environment |
| 2026-11-30 | CI runs on pull requests and the merge queue, not on `main` |
| 2026-12-01 | The immediate search of an artist or author starts off every time it is added (T122) |
| 2026-12-01 | Pull requests need no screenshots; one light and dark visual pass of all screens comes before the next release (T168) |
| 2026-12-01 | A request that completes while its series is only partly available notifies the requester |
| 2026-12-02 | The `integration` check is required before a pull request can merge (with `repo-checks` and `flutter`) |
| 2026-12-02 | Until v1.0 the owner is the only user: v0.1.0-beta.1's release page gets no warning about manual import, and effort for hypothetical beta users is deferred (the owner will remind at v1.0) |
| 2026-12-02 | App lock is offered on Android 11 and later only: before, the screen lock is a screen of its own that the system may destroy the app under, and the answer cannot be kept safely (T155) |
| 2026-12-05 | Code has no comments: names and tests carry the meaning, reasons go in pull request descriptions and here; CI enforces it (`.github/scripts/check_comments.py`), `tool/strip_comments.py` removes them |
| 2026-12-05 | The merge queue skips the code checks when the tree it tests is one that a pull request run passed: the run's `attest` job posts the status `ci-tree-verified` ("tree <hash>") on the pull request's head, and the queue's `changes` step accepts only a success from the Actions bot whose hash is the queue commit's tree. Any other case, or any error, runs the full suite (the fallback); to turn the skip off, delete the `merge_group` branch of `.github/actions/changes/action.yml` |
| 2026-12-05 | The Sonarr calendar shows Sonarr's six statuses in Sonarr's order, with Sonarr's markers; unmonitored episodes and the other calendar options are per profile, and monitored only stays the default (#270) |
| 2026-12-05 | New-episode markers (Sonarr): a series is new by the files it gained since it was last opened (seen state is a local table `seen_series`, schema 4, never exported); the marker clears after the series has been open 2 seconds; a series never opened is new only if added within 7 days, so the first run does not mark the whole library; the count comes from `statistics.episodeFileCount` and the episodes shown as new are the files added last; "Caught up" is Downloaded with nothing new |
| 2026-12-05 | The Sonarr series header shows status (icon and word, with its meaning on tap), running years, network, runtime, certification, rating, airings and the links to TheTVDB, IMDb, TheMovieDB, TVmaze, Trakt and MDBList; the path is read-only and no link carries a key: each is `https`, a fixed host and a numeric id (an IMDb id only as `tt` and digits) (#263) |
| 2026-12-05 | Sonarr statistics (#279) are computed on the phone from `GET series` (already read for the library), `calendar` and `history/since` for a 90-day window read once per visit; the 7, 30 and 90 day views slice that window, 90 days is drawn in weeks. Unaired and unmonitored episodes are one slice because the series list cannot tell them apart; size by file quality is not drawn because it needs one `episodefile` read per series; charts are plain widgets with no charting package, each with a sentence and a table toggle |
| 2026-12-05 | Sonarr history and blocklist filters (#273) are asked of the server, so paging stays honest: one event kind at a time (Imported is Sonarr's `downloadFolderImported`, number 3; `seriesFolderImported` shows only under All), series, quality and language ids as repeated parameters, one protocol for the blocklist (both chosen means none sent). The blocklist also keeps only what matches on the client, in case an older server ignores a parameter. A filter change drops the loaded pages and reads page 1 again. A series chosen on one Sonarr is not sent to another; other services are hidden while a filter is in use. Filters are kept for the session, not saved |
| 2026-12-05 | Sonarr episode files (#269) are managed from one list per series or season (`Manage episode files` in the series menu and on a season), opened with `GET episodefile?seriesId=`. A selection can be changed with one `PUT episodefile/bulk` (a list of `{id, quality, languages, releaseGroup}`; each file keeps its own quality revision; only the fields the user changed are sent, so no path, relative path or scene name is ever written) or deleted with one `DELETE episodefile/bulk` (`{episodeFileIds}`), after a confirmation that names the files and the consequence; the delete reads the list again first and refuses when a selected file is no longer listed with the same path. The bulk PUT was tried on the pinned 4.0.0.748, 4.0.20.3014 and 5.0.0.3041 containers (v5 dropped `PUT episodefile/editor`, so the bulk list is the one shape all three accept). Qualities and languages come from `qualitydefinition` and `language` (ids below 0 are not offered). A failed bulk request keeps its files in the list, marked, with the selection; an unknown outcome reads the list again and does not mark them. Renaming, moving and path editing are not offered, and the single-file edit `PUT episodefile/{id}` is not used |

## Open

- Owner: register the application id and signing certificate for Android developer verification.
