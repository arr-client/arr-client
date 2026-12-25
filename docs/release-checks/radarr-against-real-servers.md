## Radarr against real servers

Verdict of round 1: **no data loss, no crash, no wrong write found**. One known wrong label was
confirmed on both versions ([#235](https://github.com/arr-client/arr-client/issues/235): a movie whose
finished download Radarr will not import reads "Downloading"), and one cosmetic finding is new
([#242](https://github.com/arr-client/arr-client/issues/242)). Radarr stays **partly verified**: the
list under "Not run in round 1" is long, and the matrix does not call a row verified before a later
round has run it or put it to a stand-in.

Date: 2026-12-04, about 22:00 to 23:00 UTC (the container clock; the emulator was in GMT). Build: a
release build (R8, signed with a throwaway key that was deleted afterwards, x86_64 only, `flutter
build apk --release --target-platform android-x64 --split-per-abi`) of **e73e34e** (main) on an Android
16 emulator (`google_apis`, Pixel 6, its own adb server), driven through `adb` and the accessibility
tree (`tool/release_gate/ui.py`). The servers were throwaway containers:

- **5.6** is Radarr **5.6.0.8846** (`lscr.io/linuxserver/radarr:5.6.0.8846-ls224`, built 2024-05-14),
  the minimum the app enforces (the first with the wanted lists).
- **7.0** is Radarr **7.0.3.10918** (`7.0.3.10918-ls329`), the newest stable of the dev stack and the
  version the app was tested with. No beta or develop build was tried: the newest nightly tag at the
  time was 7.1.1 and it is **not run**.
- **qB 4.4** is qBittorrent 4.4.5 (`4.4.5-r3-ls230`), one for each Radarr (a torrent has one hash, so
  two Radarrs cannot share one client), **Bazarr** is 1.6.2 (linked to 5.6 only), nginx 1.31.10 as a
  fake Torznab indexer and as the HTTPS, login-page, header and basic-authentication proxies.

The movies are real public ones with their metadata from Radarr's own source and no media: Night of
the Living Dead, Nosferatu, Metropolis, A Trip to the Moon, Plan 9 from Outer Space, Big Buck Bunny,
Sintel, Charade, and Avengers: Doomsday (announced, so "Unreleased"). The app showed both Radarrs in one
library; a third entry, "Radarr TLS", was 5.6 again behind the HTTPS proxy. Three ways to make what the
stack cannot make by itself, none kept:

- **Releases**: a fake Torznab indexer (nginx, five made-up releases for each movie: 1080p, 720p, 2160p,
  German 1080p, 480p, with real `.torrent` files), a custom format "Gate group" with score 150 on
  three profiles, and `.torrent` files of two generated videos (130 s and 95 minutes, x264, 160x120)
  that sit in the shared downloads folder, so qBittorrent has them complete at once.
- **Import blocked, manual import**: the 130 s video, which Radarr 5.6 and 7.0 both hold as "Waiting to
  import" with the reason "Sample". The 95 minute one imported by itself.
- **Stalled downloads**: torrents of random hashes with no source ("The download is stalled with no
  connections").

### Results

Dates are UTC. Every action below was read back from the server unless it says otherwise.

| Story | Check | Versions | Result |
|---|---|---|---|
| 1 | Connect with the API key; wrong key; a closed port; the address of qBittorrent | 5.6 (all four) | Pass: "Connected to Radarr 5.6.0.8846"; "API key rejected" with the hint about the proxy; "No answer"; "Not a Radarr server" |
| 1 | Connect with the API key | 7.0 | Pass: "Connected to Radarr 7.0.3.10918", no newer-version note (it is the tested version) |
| 1 | HTTPS under a sub-path, self-signed certificate: refused, reviewed (the fingerprint was compared with `openssl x509 -fingerprint`), trusted, saved | 5.6 | Pass |
| 1 | The server presents another certificate: "Certificate changed", old and new fingerprint shown (both matched `openssl`), "I know why it changed", trusted, saved | 5.6 | Pass |
| 1 | A proxy with a sign-in page; a proxy that needs a header (403, then the header given); a proxy with basic authentication and the header ("API key rejected" with the hint, then both given) | sign-in page and basic authentication on 5.6, header on 7.0 | Pass: "Got a web page instead"; "Access refused"; connected |
| 2 | Library: list and grid, state labels Missing, Unmonitored, Unreleased, Downloading, Downloaded; the Missing filter (5 of 9 movies, as the server has them); sort by year (descending) and by size on disk; the title filter; one service chip | 5.6 for the filters; both for the labels | Pass, apart from [#235](https://github.com/arr-client/arr-client/issues/235) |
| 2 | A finished download that Radarr will not import ("Waiting to import", reason Sample) reads "Downloading" in the library | 5.6, 7.0 | **Finding** [#235](https://github.com/arr-client/arr-client/issues/235) (existing, confirmed) |
| 2 | Movie screen of a movie with no file, and with a file (quality, size, languages, video and audio codecs, path), its history, the cast and crew | 5.6, 7.0 | Pass. The screen does not show tags or the minimum availability; they are in the edit sheet |
| 2 | Monitored switch of the movie screen, both ways | 5.6 | Pass: `monitored` false, then true on the server |
| 2 | Search automatically from the movie screen | 5.6 | Pass: `MoviesSearch`; the screen said "Completed search for 1 movies. 1 reports downloaded." |
| 2 | Edit one movie: quality profile, minimum availability, a tag, then every field of the movie compared with the one read before | 5.6 (Charade), 7.0 (Metropolis, with the switch of the edit sheet) | Pass: only those fields changed; on 7.0 the server also moved `releaseDate`, which it derives from the minimum availability. The sheet has no path field |
| 2 | Edit two movies at once (quality profile, add a tag) | 7.0 | Pass |
| 2 | Delete a movie: files only, exclusion only, both, neither | files only on 5.6 (the folder was gone, no exclusion); exclusion only on 5.6 and 7.0; both on 5.6 (Sintel) and 7.0 (Metropolis); neither on 5.6 and 7.0 | Pass; the exclusion list and the folder were read back |
| 2 | Delete the file of a movie (the movie stays, the file and folder content gone) | 7.0 | Pass |
| 3 | Search by title, by `tmdb:ID` and by `imdb:ID`; "Already added" with "Open in" for each service that has it; add with a second root folder, quality profile HD-720p, monitor "Movie and collection", minimum availability "In cinemas", a tag | 5.6 (search, add, tmdb), 7.0 (imdb:, "Already added") | Pass: path under the second folder, profile 3, `inCinemas`, tag 1 |
| 3 | Add with "Search for it now" off and on | 5.6 | Pass: no search with it off; `ReleaseSearchService: Searching indexers` with it on. The switch starts on and keeps the last position |
| 3 | Add of a movie that is on the exclusion list, with the preselected options | 7.0 | Pass |
| 3 | The sheet is open, the movie is added elsewhere, then "Add" | 5.6 | Pass: "Radarr min already has Big Buck Bunny" and "Open in Radarr min" |
| 4 | Interactive search: 40 releases from one indexer, size, age, quality, languages, seeders, leechers, score (150 on 7.0 with the custom format; 0 on 5.6, searched before the format existed), rejections ("Quality for release in queue already meets cutoff", "English is wanted, but found German", "Unknown Movie" for other movies' releases); sort by server ranking, score, seeders, size, age, title; filters by protocol, indexer, quality, language and "Hide releases that need confirmation" (the sheet) | 5.6 (list, rejection, grab), 7.0 (list, score, sort, filters) | Pass. The filters sheet was opened on 7.0 and not applied |
| 4 | Grab of a rejected release: the reasons are repeated, "Grab anyway", `grabbed` in the history | 5.6 | Pass |
| 4 | Queue: rows with percentage and remaining size, "Download client warning" with the server's reason, "Queued", "Waiting to import" with the reason "Sample"; the queue entry screen | 5.6, 7.0 | Pass |
| 4 | Manual import of the file Radarr would not import (reason Sample, confirmation, "accepted the import", "reports that the import finished"), then the file on the server | 5.6, 7.0 | Pass |
| 4 | Remove two entries with "remove from the download client" and "block": the blocklist has both, qBittorrent no longer has the torrents | 5.6 | Pass |
| 4 | Remove two entries with the client's copy kept and no block | 7.0 | Pass: the torrents stayed in qBittorrent, nothing was blocked |
| 4 | History: Grabbed, Imported, Download failed with the message and the release group; "Mark as failed" (confirmation, blocklist entry) | 5.6, 7.0 | Pass |
| 4 | Blocklist: three entries, remove one with the confirmation | 5.6 | Pass |
| 4 | Wanted, Missing and Cutoff unmet (the movie with a 480p file under a 720p cutoff); "Search" for one movie; the "Search all" confirmation | 5.6 (Missing, Search one, Cutoff unmet list), 7.0 (Cutoff unmet list, "Search all" confirmation, cancelled) | Pass: one `MoviesSearch` for each tap, and "Radarr min accepted a search for Charade." |
| 4 | Calendar and Home's "Coming up": the release of Avengers: Doomsday, "In cinemas", 2026-12-16, from each service; "Downloaded today" | 5.6, 7.0 | Pass for the cinema date. No digital or physical release fell in the window (not run) |
| 5 | Home: health ("New update is available" on 5.6) and disk space | 5.6, 7.0 | Pass |
| 10 | Notifications, three kinds on both versions, from the WorkManager checks (at 22:36 and 22:51) for what was made after the switches were turned on: "Imported" (7.0, a manual import), "Download needs attention" (5.6 and 7.0, a grab marked failed through the API), "Server error" for the download client stopped (5.6: the sentences of the server; 7.0 as in the next row) | 5.6, 7.0 | Pass |
| 10 | The text of a 7.0.3 health check is the key `DownloadClientStatusCheckAllClientMessage` | 7.0 | **Finding** [#242](https://github.com/arr-client/arr-client/issues/242), cosmetic: Radarr 7.0.3 sends the key, 5.6.0.8846 sent "All download clients are unavailable due to failures" |
| 10 | Bazarr 1.6.2 linked to 5.6: the Subtitles block on a movie ("Missing: en", "Manage in Bazarr"); "Search and download en" ("Request sent to Bazarr"); "Search providers" (error 500 with the reason "All providers are throttled" shown); "Synchronize" (the cue times of the made-up file moved: the first cue from 1.000 s to 0.019 s); "Delete subtitle" (the file gone); the chooser of linked services offers 5.6 and 7.0 | 5.6 (Bazarr), 7.0 (the chooser only) | Pass. No provider was reachable, so no subtitle was found; the subtitle was a made-up file |
| 11 | The server stopped: "Saved data from N minutes ago", "The server did not answer", the switch and the actions disabled, Retry; started again, Retry recovers | 7.0 | Pass |
| 11 | The server paused (a stall): the library said "did not answer" with the saved data after about 30 s | 5.6 | Pass |
| 11 | The API key changed on the server and the server restarted: "The API key was rejected. Edit the service to correct the API key", Services says "API key rejected", the app stopped trying; the key corrected in the form, "Connected" | 5.6 (and "Radarr TLS", the same server behind the proxy) | Pass |
| 12 | 200% text (font scale 2.0): the library, a movie screen and the edit sheet; `ui.py audit` for unnamed or small controls | 7.0 | Pass: no overflow, "no findings" |

Not a finding, but seen: the fake indexer ignores the search query and always answers with the
releases of every movie, so Radarr 5.6.0.8846 and 7.0.3.10918 listed those of other movies with the
rejection "Unknown Movie" (40 of 40 releases). That is an artifact of the fake indexer: a real indexer
filters by the query. The app shows what the server sends. The queue of a Radarr keeps the entries of movies that were
deleted from it, and the app lists them.

Defects of this round, ranked (data loss, wrong data, crash, missing feature, cosmetic):

1. **Wrong data (minor)**, [#235](https://github.com/arr-client/arr-client/issues/235) (filed before
   the run, from the code, confirmed on 5.6.0.8846 and 7.0.3.10918): a movie with a finished download
   that Radarr will not import reads "Downloading" and has no "Needs attention" state or filter.
2. **Missing feature**, [#236](https://github.com/arr-client/arr-client/issues/236) (filed before the
   run, not a run finding): the contract fixtures are of 7.0.3 only, so nothing but this record covers
   5.6.
3. **Missing feature**, [#237](https://github.com/arr-client/arr-client/issues/237) (filed before the
   run): the movie screen has no widget-level accessibility check. The 200% run above is on an
   emulator only.
4. **Cosmetic**, [#242](https://github.com/arr-client/arr-client/issues/242): the key text of a 7.0.3
   health check.

### Not run in round 1

- **Movie actions**: "Refresh metadata" and "Rescan files" from the movie menu; the monitored switch of the
  movie screen on 7.0 (the edit sheet's switch ran on 7.0); "Search automatically" on 7.0; the library's other filters (monitoring, quality profile, tag)
  and sorts on 7.0, and "Date added".
- **Release checks of the search**: a release with a custom-format score other than 150 or a language
  other than English and German; a real indexer; an interactive search on a movie that Radarr 7.0 has
  a file for.
- **Bulk edit** of monitoring and removing a tag (only the quality profile and adding a tag ran, on
  7.0 only); Wanted "search several" (selected items; one ran, and "search all" only to its confirmation).
- **Home**: the earlier days of "Downloaded today" and "Recently added" (only today's list ran).
- **On 5.6, not run**: the bulk edit, the delete of a movie's file,
  the edit sheet's monitored switch and the Cutoff unmet "Search all"
  confirmation: these ran on 7.0 only (Home's "Downloaded today" rows were seen on both).
- **Changes made elsewhere and refusals** (audit items US2-6, US5-8, US5-1, US4-3): a movie deleted
  on the server while the app shows it (the app says so and leaves the list); a movie changed
  elsewhere meanwhile, then an edit from a stale screen (only the changed fields applied); the
  monitoring switch reverting, with the server's reason, when the server refuses it; grabbing a
  delayed queue item ("grab now").
- **Collections**: the app has no collection screen (only the monitor option "Movie and collection",
  which the server accepted; the collection's own state was not read back).
- **The calendar's digital and physical releases**: no movie of the run had one in the window.
- **Queue and history**: "Import blocked" (an entry that Radarr itself marks `importBlocked`; this run
  produced "Waiting to import" with a warning), "Remove" with the client's copy kept and block together,
  "Search for a replacement", and the history's "Mark as failed" of an imported release.
- **Notifications**: the "Health problem" for a warning that becomes an error; an event summary above
  five events; notifications over days. "Imported" was seen on 7.0 only, "Download needs attention" and
  "Server error" on both.
- **Failures**: an answer cut in the middle, a slow (10 and 40 s) answer, a locked database, and an
  expired certificate; a restart without a changed key; a changed key on 7.0; the server paused on 7.0.
- **Scale and platform**: libraries of 500 and 1500 movies, the dark theme, TalkBack, other time zones,
  the update over v0.1.0-beta.1, a physical phone, other Android versions, the arm64 APK.
- **Bazarr** with 7.0: only the chooser was seen. A real provider.
- **Other versions**: a Radarr between 5.6 and 7.0, and Radarr 7.1.x (nightly) and develop.
- **Interactive search language, "Unknown" language and the movie's original language**, beyond the
  rejection "Original Language (English) is wanted, but found German" seen on 7.0.

What only a person or a device can check (a physical phone, TalkBack, real indexers and providers,
the release-key update path) is, as for Sonarr, not claimed by anything in this section
([the list](sonarr-against-real-servers-t082.md#sonarr-what-is-left-for-the-owner)).

### Round 2: the adapters of the new Radarr work against real servers

Verdict of round 2: **no defect found, no issue opened**. The work merged since round 1 that this round
could reach without a device (the movie file card #394, the movie bulk actions #395, the queue state
rule and Wanted of #400, the library filters of #390) read and wrote as designed on Radarr 5.6.0.8846
and 7.0.3.10918, and the lookup facts of the queued #401 mirrored the server's records on both. Round
1's [#235](https://github.com/arr-client/arr-client/issues/235) (a finished download Radarr will not
import read "Downloading") is gone on both versions. Radarr stays **partly verified**: this round ran
no release build, no screen and no device.

Date: 2026-12-07, from about 10:40 UTC (the container clock). **How it differs from round 1**: no
emulator and no APK. The app's own code ran in a throwaway Dart test (not committed) against live
containers: the app's real HTTP client (`InstanceHttpClient`, the `X-Api-Key` header) behind the
module's allow-list client, into the real `RadarrLibraryAdapter` (reads, `LibraryBulk`),
`RadarrFiles`, `RadarrWantedAdapter`, `RadarrQueueAdapter`, `RadarrLookupAdapter` and the module's
`probe`. Every result below was read back from the server by a separate plain request, not from the
adapter's own answer, unless it says otherwise. Code under test: main at **a7332ae1** (it holds #394,
#395, #400 and #390), plus, for the lookup rows only, the two library files of #401 at its head
**b4b8b08e** laid over it for the run and removed again (#401 was not merged). #402 (Seerr's discover
chips, merged while this round ran) is not Radarr and was not exercised.

Servers, all throwaway: Radarr **5.6.0.8846** (`lscr.io/linuxserver/radarr:5.6.0.8846-ls224`) and
**7.0.3.10918** (`7.0.3.10918-ls329`), one qBittorrent 4.4.5 (`4.4.5-r3-ls230`) for both (each Radarr
with its own category and its own torrents), and nginx 1.31.10 serving made-up `.torrent` files.
Containers, volumes, the network and the qBittorrent image were removed afterwards. The movies were the
real public ones of round 1 (Nosferatu, Metropolis, Big Buck Bunny, Charade, Night of the Living Dead,
Avengers: Doomsday as "Unreleased") with metadata from Radarr's own source; their files were 2-byte
stand-ins named like releases, so there is no media info on any file. Releases were made with
`release/push` (made-up torrents that nobody seeds, and one with payload already in the downloads
folder). Radarr's quality profile "HD-1080p" was given upgrades and "Any" language for the grab of an
upgrade.

| Item | Check | Versions | Result |
|---|---|---|---|
| #394 File card | The card's reads of `GET moviefile` for a file: quality and its revision, size, languages, release group, cutoff flag, path, relative path, date added, score | 5.6, 7.0 | Pass: quality, path, relative path, size and the cutoff flag equal the server's record (a 720p file under a 1080p profile reads Below cutoff) |
| #394 | The qualities and languages offered: 30 qualities on both, 46 languages on 5.6 and 59 on 7.0, none below id 0 | 5.6, 7.0 | Pass |
| #394 | One change of quality (Bluray-1080p), language (German) and release group: `PUT moviefile/editor` with `movieFileIds` and exactly those three fields | 5.6 (202), 7.0 (200) | Pass: all three read back; path, relative path, scene name and size unchanged |
| #394 | A change of the release group alone: only `movieFileIds` and `releaseGroup` were sent | 5.6 (202), 7.0 (200) | Pass: quality and languages unchanged |
| #394 | `PUT moviefile/bulk` (a probe with an empty list, never sent by the app) | 5.6, 7.0 | 5.6: 404, the route is absent. 7.0: 500 "Sequence contains no elements", so the route exists. The app does not use it |
| #394 | `PUT moviefile/editor` with no ids, and with an id that no file has: 500 on both versions; `DELETE moviefile/99999`: 404 on both | 5.6, 7.0 | Seen. The app shows the 500 as a server error and re-reads the file before every write, so the stale case does not arise from the card |
| #395 Bulk | Monitoring off and on for two movies: `PUT movie/editor` with `movieIds` and `monitored` | 5.6 (202), 7.0 (200) | Pass: both movies changed and changed back; two other movies, the quality profile, tags and path of the changed ones untouched |
| #395 | Rename files for two movies (Radarr's "rename movies" setting turned on first): `POST command` `RenameMovie` with `movieIds` | 5.6 (201), 7.0 (201) | Pass: the command completed ("All movie files renamed for Charade" on 5.6, "1 movie files renamed for Charade" on 7.0), the file names changed on the server and on disk |
| #395 | Delete one movie with the import exclusion and no files: `DELETE movie/editor` with `movieIds`, `deleteFiles`, `addImportExclusion` | 5.6, 7.0 (200 on both) | Pass: the movie is gone, the app dropped only that movie from its saved list, the exclusion exists. **Seen**: on 5.6 the exclusion shows about one second after the 200 (a read at once found none; a second experiment on a fresh movie showed it after 1 s), on 7.0 at once. Not an app defect: the app does not read exclusions after a delete |
| #395 | Delete three movies with `deleteFiles` true and no exclusion, one of them with a file | 5.6, 7.0 (200 on both) | Pass: all three gone, the other two movies kept, the file and its folder gone from disk, no exclusion added for them (5.6's list also held one exclusion from a separate experiment, noted above) |
| #395 | Delete of an id the server does not know: `DELETE movie/editor` | 5.6, 7.0 | 500 on both; the app returns a server error (it does not take the 404 of a single delete for "gone") |
| #400 Queue/state | A download stalled with no connections (status `warning`, tracked `downloading`, `errorMessage` "The download is stalled with no connections", no `statusMessages`) of a movie with no file | 5.6, 7.0 | Pass: the movie reads Needs attention in the library, on its own read, and in Wanted. This is the case of round 1's #235 turned the right way round |
| #400 | A finished download Radarr will not import (status `completed`, tracked `importPending` with `trackedDownloadStatus` `warning`, reason "Unable to determine if file is a sample"; 5.6 adds "One or more movies expected in this release were not imported or missing") | 5.6, 7.0 | Pass: Needs attention; the list state equals the single-movie state |
| #400 | A paused download (status `paused`, tracked `downloading`, no message) of a movie that has a file (an upgrade), which is also in Cutoff unmet | 5.6, 7.0 | Pass: Downloading in the library and in Wanted's Cutoff unmet; the unmonitored and unreleased states of the other movies unchanged |
| #400 | The queue entry of a deleted movie: it stays in Radarr with no movie id (5.6: `importPending`, 7.0: `importBlocked`), and is not shown against any other movie | 5.6, 7.0 | Seen, as in round 1 |
| #400 Wanted | Missing and Cutoff unmet: every order the app offers on that version (title, in cinemas, digital release, physical release, and "date added" on 5.6 or "last search" on 7.0), each ascending and descending, against the server's own answer for the same query | 5.6 (5 orders), 7.0 (5 orders) | Pass: the same movies in the same order in all 40 lists. The lists were short (three missing, two under the cutoff), so a tie could hide a wrong order |
| #400 | Wanted with unmonitored movies included, and the missing count | 5.6, 7.0 | Pass: empty list as on the server (every movie was monitored); the count was 3 and the server's |
| #390 Filters | For each of six movies: year, root folder, added bucket, genres, studio, certification, original language and release status as facets; the four quick filters (Missing, Downloaded, Released, Wanted) against the server's flags; the words searched (title, 3 to 34 alternate titles) and ids (TMDb and IMDb) | 5.6, 7.0 | Pass: every facet equals the record (the root folder is the folder the path starts with), the quick filters agree on all six movies on both versions, an alternate title of Nosferatu is among the searchable words |
| #401 Lookup facts (head b4b8b08e, not merged) | Eight searches by title, `tmdb:` and `imdb:` (24 results, the first three of each read, 13 in all): runtime, studio, certification, genres, release status, rating with its source, info link; "Already added" with its ref kept after `find` | 5.6, 7.0 | Pass: all facts equal the server's record. An empty studio or a zero runtime reads as not given; IMDb preferred, TMDb when it is the only one (10.0 for an announced entry), none when the only rating is 0; Trakt, which 7.0 adds, is not chosen; a movie announced but not released reads Announced. Without #401 (main) a candidate has none of these facts |

Not a finding, but seen: the paused torrent kept the stalled message in Radarr's queue for about a
minute after qBittorrent paused it, until the monitored downloads were refreshed; the app shows what the
server's queue says. A Wanted page carries no total (the app does not keep `totalRecords`); nothing in
the lists above needed it.

Defects of this round: none. The other defects of round 1 ([#236](https://github.com/arr-client/arr-client/issues/236),
[#237](https://github.com/arr-client/arr-client/issues/237), [#242](https://github.com/arr-client/arr-client/issues/242))
were fixed and closed after round 1 and were not re-checked in round 2 (the 7.0.3 health text of #242 was not run).

#### Not run in round 2

- **Every screen, the release build and any device**: this round ran adapters, not widgets. The file
  card, the bulk dialogs, the tile states and the lookup tile lines were not looked at, and neither was
  anything at 200% text, in the dark theme or with TalkBack.
- **#394**: the file card's media details (video, audio, bit depth, dynamic range, subtitles, run time,
  custom format names), because the files were stand-ins with no media info; a Proper or Repack revision
  kept by an edit (the files were revision 1, so "kept" was only seen for revision 1); the delete of a
  file from the card; a lost answer (`OutcomeUnknown`); the file history button.
- **#395**: a delete with the files kept for a movie that has a file; a selection that mixes services or
  kinds; the busy and refusal paths of the dialogs; the monitoring dialog's wording.
- **#400**: a queue entry Radarr marks `importBlocked` or `failed` for a movie that still exists (the
  only `importBlocked` seen belonged to a deleted movie), `failedPending`, an `importPending` entry with
  no warning, and a movie with two entries at once (a transfer beside a blocked entry: the ranking is
  covered by unit tests only); the percentage and the Search button of a tile; the header; a download
  that actually transfers (the torrents had no source).
- **#390**: saved filters (local only), the Filters sheet, search in the app's box, the added buckets
  other than "last 7 days", the rating and runtime sorts, a library of any size.
- **#401**: the lookup tile in the search screen; a Radarr search result for a movie that Radarr 5.6 or
  7.0 gives no studio, runtime or rating and no other source than TMDb beyond the ones seen.
- **#402**: Seerr's discover chips (not Radarr; no Seerr was started).
- Everything in "Not run in round 1" that this list does not name, including Radarr 7.1 and develop.
