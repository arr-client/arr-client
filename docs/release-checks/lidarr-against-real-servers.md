## Lidarr against real servers

Three rounds are recorded here: round 1 (2026-12-07, adapters), [round 2](#round-2-the-lidarr-work-merged-since-round-1-and-a-first-look-at-the-screens) (2026-12-08, adapters and a first look at the screens on an emulator) and [round 3](#round-3-the-whole-lidarr-module-on-main-against-both-versions) (2026-12-10, adapters, the whole module on `main` at bfd5df28). The newest is the one that describes `main`; the earlier ones are kept as they were written.

Verdict of round 1: **no crash found, and one write that ends in the wrong state**. Adding an album of an
artist that is not in the library leaves the album and the artist unmonitored once Lidarr has refreshed
the new artist ([#425](https://github.com/arr-client/arr-client/issues/425)). Three smaller findings:
the combined artist and album search fails as a whole when only Lidarr's album lookup fails
([#426](https://github.com/arr-client/arr-client/issues/426)); changing an artist's metadata profile in the
edit sheet makes Lidarr remove albums and the sheet does not say so
([#427](https://github.com/arr-client/arr-client/issues/427)); and two history events read "Other event"
([#428](https://github.com/arr-client/arr-client/issues/428)). The audit's
[#411](https://github.com/arr-client/arr-client/issues/411) (a stalled download reads Downloading) was
confirmed on 2.0.7.3849 and commented on. Lidarr is **partly verified**: this round ran the adapters, not
a screen and not a device, and the "Not run" list below is long.

Date: 2026-12-07, about 14:15 to 15:00 UTC (the container clock). **How it was run**: no emulator and no
APK. The app's own code ran in throwaway Dart tests (not committed): the app's real HTTP client
(`InstanceHttpClient`, the `X-Api-Key` header) behind the module's allow-list client, into the real
`LidarrModule.probe`, `LidarrLibraryAdapter` (reads, edit, `bulkEdit`, delete, `deleteFile`),
`LidarrLookupAdapter`, `LidarrCommandAdapter`, `LidarrReleaseAdapter`, `LidarrQueueAdapter` (manual import
included), `LidarrHistoryAdapter`, `LidarrCalendarAdapter` and `LidarrWantedAdapter`, and the shared health
read. No request left the module's allow-list. Every result below was read back from the server by a
separate plain request (not from the adapter's own answer) unless it says otherwise. Code under test: main
at **b1d053f7** (the commits after it are documents only).

Servers, all throwaway containers:

- **2.0** is Lidarr **2.0.7.3849** (`lscr.io/linuxserver/lidarr:2.0.7.3849-ls153`, built 2023-12-10), the
  newest 2.0.x; the minimum the app enforces is 2.0 and **2.0.0 itself was not run**.
- **3.1** is Lidarr **3.1.6.5079** (`3.1.6.5079-ls50`, the tag of the dev stack and of the recorded
  fixtures), the version the app was tested with. No newer build was tried (the newest tags were develop
  and nightly 3.2.x): **not run**.
- One qBittorrent **4.4.5** (`4.4.5-r3-ls230`) for both (each Lidarr with its own category), and nginx
  1.31.10 as a fake Torznab indexer and as the host of made-up `.torrent` files. Lidarr's own metadata
  service on the internet answered the lookups, so artists and albums are real MusicBrainz ones (Portishead,
  Boards of Canada, Kraftwerk, Aphex Twin, Daft Punk, Burial, Tricky, Massive Attack, Orbital).
- Files were generated: tiny MP3s with ID3 tags (artist, album, title, track number) and silent frames,
  which Lidarr read as MP3-128. Four tracks of Portishead's Dummy were put under the artist folder and
  imported by the app's own "Rescan files" command. The indexer returns the same six made-up releases for
  every query; Lidarr's RSS sync grabbed two of them by itself (stalled torrents with no source). One
  more release came from `release/push` with a made-up torrent whose payload (one MP3 of Dummy) already
  sat in the downloads folder: qBittorrent had it complete, and Lidarr held it as import failed ("Has
  missing tracks"), the case for the manual import.

Containers, volumes, the network, the qBittorrent image and the 2.0.7 image were removed afterwards, and
so were the scratch files.

### Results

Every action below was read back from the server unless it says otherwise. "Both" is 2.0.7.3849 and
3.1.6.5079.

| Area | Check | Versions | Result |
|---|---|---|---|
| Connect | `probe`: the version it reports equals `system/status`; no newer-version note | Both | Pass: 2.0.7.3849 and 3.1.6.5079 accepted (minimum 2.0, tested 3.1.6.5079) |
| Connect | A wrong API key; a closed port; the address of qBittorrent (read from the host, it answers 401 to the app) | Both | Pass for the first two: `AuthFailed`, `Unreachable`. The qBittorrent address reads as `AuthFailed` ("API key rejected"), not "Not a Lidarr server"; a non-Lidarr JSON answer was not run |
| Search | Artist and album lookup of "portishead": 3 artists and 10 albums, titles, MusicBrainz ids and order equal to `artist/lookup` and `album/lookup`; `lidarr:<id>` finds the artist | Both | Pass |
| Search | The add options: quality profiles, metadata profiles, root folders and tags are the server's; the seven monitor options | Both | Pass |
| Add | Add an artist with the second root folder, quality profile 3, metadata profile, a tag and monitor "First": the path is under the second folder, profile and tag read back, only the oldest album monitored | Both | Pass |
| Add | Add with monitor "Latest" (only the newest album), "All" (2 of 2), "Future" (0 of 14), "Missing" (5 of 5), "Existing" (0 of 10; no files) | Both | Pass |
| Add | Add with "Search for missing albums" on (Burial): `MissingAlbumSearch` ran | 3.1 and 2.0 | Pass |
| Add | The same artist added a second time | Both | Pass: `Conflict` (the 400 with `ArtistExistsValidator`) |
| Add | Add an album of an artist that is not in the library (Kraftwerk, "Autobahn", monitor none): the album and the artist were created | Both | **Finding** [#425](https://github.com/arr-client/arr-client/issues/425): monitored at the 201, unmonitored with every other album after the refresh of the new artist |
| Library | The artist list (5 artists on 3.1, 4 on 2.0): title, monitored, quality profile, path, size on disk and tags of each equal the raw record; the state words (Partly downloaded, Missing, Unmonitored, Downloaded) | Both | Pass |
| Library | One artist; its albums (title, monitored, release date, type, size on disk); an album's tracks (number, disc, duration, has-file) and the track files (id, path, size, quality MP3-128); the cached list; credits (none offered) | Both | Pass |
| Library | An unmonitored album with 4 of 11 tracks on disk reads Downloaded; Lidarr's own `trackCount` for it is 4 | Both | Seen. It follows Lidarr's counts |
| Commands | "Rescan files": accepted, completed, `commandStatus` equals the server; the 4 stand-in MP3s became track files (MP3-128) | Both | Pass |
| Commands | Search automatically for an album and for an artist, refresh album, refresh artist: started, completed, status equals the server | Both | Pass |
| Monitor | The album switch off and on: only that album changed; the artist switch off and on: the rest of the record unchanged | Both | Pass |
| Monitor | The seven monitor options applied to an artist with 3 albums (`albumstudio`): All, None, First, Latest, Existing (the album with files), Missing (the two without), Future | Both | Pass. Future was checked against an empty set only: no album of the data had a release date to come |
| Edit | Quality profile and tag changed: only those two fields differ afterwards; changed back: the record equals the one read before; the monitored switch alone | Both | Pass. Lidarr also queued a `MoveArtist` with the same source and destination and `moveFiles` false after each edit: nothing was moved |
| Edit | The metadata profile changed to "None" | 3.1 through the adapter, 2.0 by the same request made by hand | **Finding** [#427](https://github.com/arr-client/arr-client/issues/427): the two albums without files were gone one second after the 202; back to "Standard" they stayed gone until a refresh of the artist |
| Bulk | `PUT artist/editor` for two artists: monitored, quality profile, add a tag; then remove the tag; then monitored off | Both | Pass: only those fields moved; a third artist was untouched |
| Search | Interactive search of an album and of an artist: 6 releases from the one fake indexer; guid, indexer, title, size, quality, seeders, leechers, download-allowed and every rejection equal `GET release`. The rejections were "Wrong album", "Album wasn't requested", "Release in queue already meets cutoff: MP3-128 v1" and "FLAC is not wanted in profile" | Both | Pass |
| Search | Grab of "Portishead - Dummy (1994) MP3 320": the queue holds it, a `grabbed` event names the album, qBittorrent has the torrent in the instance's category | Both | Pass |
| Queue | The queue (2 entries each time): title, download id, album, artist, quality, size, size left, client, protocol equal the raw entry. A stalled entry (status warning, tracked downloading, "The download is stalled with no connections") reads status warning, severity ok, no manual import. A completed entry Lidarr could not import (`importFailed`, "Has missing tracks", "Worst track match: 50.0 % vs 60 %") reads import blocked and needs a manual import | Both | Pass. The stalled entry makes its artist and album read Downloading: confirmed [#411](https://github.com/arr-client/arr-client/issues/411) |
| Queue | Remove one entry from the client and block it; remove one with the client's copy kept and no block | Both | Pass: the first left the blocklist with the release and qBittorrent without the torrent; the second left the torrent and added nothing to the blocklist |
| History | The first page, the history of an album, of an artist (`history/artist`) and `history/since`: counts, titles, album and download id equal the raw events | Both | Pass. `albumImportIncomplete` and `downloadImported` read "Other event": [#428](https://github.com/arr-client/arr-client/issues/428) |
| History | "Mark as failed" on a `grabbed` event: a `downloadFailed` event and a blocklist entry ("Manually marked as failed", torrent, indexer name) | Both | Pass |
| Blocklist | The blocklist read equals the raw list; removing the entry | Both | Pass |
| Manual import | The candidates of the import-failed entry equal `manualimport?downloadId=`: path, size, matched artist, album, release, track id, quality MP3-128, the two rejections; the 38 qualities equal the server's definitions; the import release of the album (Dummy, CD, 11 tracks); reprocess | Both | Pass. On 3.1, after reprocess the rejection read "Album match is not close enough: 67.5 % vs 80 %" and the app still offered the import |
| Manual import | The import of that file (`ManualImport` command): "Manually imported 1 files", a fifth track file, `trackFileImported` and `downloadImported` in the history, the queue entry gone after the next refresh of Lidarr | Both | Pass. The file kept the download's name and sits in the artist folder (no rename setting) |
| Wanted | Missing (4 albums) and Cutoff unmet (the album whose files are MP3-128 under the "Lossless" profile): the same albums in the same order as the server for the app's one order, release date descending | Both | Pass. The app offers no sort and no total (it keeps no `totalRecords`); the server also sorted by `albums.title`, `artists.sortName` and `albums.added` on 3.1 |
| Calendar | The calendar window of April 2008 (Third) with unmonitored shown, and of August 1994 (Dummy) without: equal to `calendar` | Both | Pass. The window "next 30 days" held no album, so Home's "Coming up" was not exercised |
| Health | Health and disk space: sources, messages, paths, total space equal the raw reads | Both | Pass. 3.1 had no issue; 2.0 had "New update is available". The free bytes changed between two reads, the paths did not |
| Delete | The file of a track: gone from the server and from disk, the other four stayed, the album stayed with one file fewer; the same file again | Both | Pass; `NotFound` for the second |
| Delete | An album with the files kept and the exclusion on: the album is gone, the others stay, an exclusion "Kraftwerk - Kraftwerk 2" exists | Both | Pass |
| Delete | An artist: neither option; exclusion only; files and exclusion; files only (the folder was gone from disk, no exclusion); an artist already gone; reading a deleted artist | Both | Pass: each read back, `NotFound` for the last two |

Not a finding, but seen: the Lidarr queue kept the manually imported entry for a short while (it was gone
at the next read about a minute later); the metadata service of Lidarr answered 503 for the album lookup
of two of the nine terms tried, so a search can fail for reasons outside the app
([#426](https://github.com/arr-client/arr-client/issues/426)).

Defects of this round, ranked (data loss, wrong data, crash, missing feature, cosmetic):

1. **Data loss risk (server behaviour, the app does not warn)**,
   [#427](https://github.com/arr-client/arr-client/issues/427): the metadata profile in the edit sheet.
2. **Wrong data**, [#425](https://github.com/arr-client/arr-client/issues/425): an album added with a new
   artist ends unmonitored.
3. **Missing feature**, [#426](https://github.com/arr-client/arr-client/issues/426): partial search
   results when the album lookup fails.
4. **Cosmetic**, [#428](https://github.com/arr-client/arr-client/issues/428): history events read "Other
   event".
5. Existing, confirmed: [#411](https://github.com/arr-client/arr-client/issues/411) (the stalled entry
   reads Downloading; the other half, an announced album reading Missing, was not run).

Where the real servers answered as the adapter expects, which the audit doubted
([#414](https://github.com/arr-client/arr-client/issues/414)) for 2.0: `trackfile` with `albumId` and
`artistId`, `albumstudio`, `album/monitor`, `queue` with `includeUnknownArtistItems`, `history/artist`,
`manualimport`, `release` and `artist/editor` all behaved as on 3.1.6.5079, so the minimum in
`lidarr_module.dart` stays 2.0 for what ran. The only difference seen between the two versions is the
health message ("New update is available" was read on 2.0.7.3849 only).

### Not run in round 1

- **Every screen, the release build and any device**: this round ran adapters, not widgets. Nothing was
  looked at, and nothing at 200% text, in the dark theme or with TalkBack. The audit's round on an emulator
  (connect and failure classes on screen, library, artist and album screens, edit, delete, add, queue,
  history, blocklist, manual import, wanted, calendar, Home, notifications) is **not done**.
- **Contract fixtures of 2.0.7.3849**: recorded afterwards, see
  [Lidarr 2.0.7.3849 contract fixtures](lidarr-2073849-contract-fixtures.md#lidarr-2073849-contract-fixtures). 2.0.0 to 2.0.6 and the 2.x
  line between 2.0.7 and 3.1.6 have none.
- **Versions**: 2.0.0 to 2.0.6, the 2.x line between 2.0.7 and 3.1.6 (for example 2.14), Lidarr 3.2
  develop and nightly, and a Lidarr below 2.0 (the version refusal).
- **Connect and failures**: HTTPS, a self-signed or changed certificate, a proxy, basic authentication, a
  slow or cut answer, a restart, a changed key, a locked database, a server that answers with a web page;
  a Lidarr answering `appName` of another service ("Not a Lidarr server").
- **Add**: an album of an artist that is already in the library, an album with search now on, several tags,
  an add that lost a race, an artist on the exclusion list.
- **Unreleased albums**: an album with a release date to come (the state Unreleased, the calendar's coming
  up, Home), and the first half of [#411](https://github.com/arr-client/arr-client/issues/411).
- **Manual import**: files that replace a track's existing file (Lidarr deletes the old file), a mix of
  releases, a mismatched album, a download folder with many files, "Rename" and recycle bin settings.
- **Queue and download**: a download that transfers (the torrents had no source), a failed entry, a
  download client that is down, "grab now" of a delayed entry, the search for a replacement.
- **History and lists**: more than one page, the other event kinds, and Wanted past one page.
- **Files**: real audio (media information, bit depth, sample rate, the cutoff flag of a file; the adapter
  does not read the flag), and the quality of anything but MP3-128.
- **Home, notifications and the background checks**: the notification engine and Home were not run; only
  the adapters that feed them (`history/since`, health, queue) were.
- **Selection and bulk**: the library's selection sheet (the adapter's `artist/editor` was run directly),
  and that Lidarr has no bulk monitoring, rename or delete.
- **Scale and platform**: libraries of 500 and 1500 artists, other time zones, TalkBack, a physical phone,
  other Android versions, the arm64 APK.
- **Real services**: a real indexer, and a real download of music.

What only a person or a device can check (a physical phone, TalkBack, real indexers, the release-key update
path) is, as for Sonarr and Radarr, not claimed by anything in this section
([the list](sonarr-against-real-servers-t082.md#sonarr-what-is-left-for-the-owner)).

### Round 2: the Lidarr work merged since round 1, and a first look at the screens

Verdict of round 2: **no crash seen, and seven defects found and filed**, none of which loses data:
[#448](https://github.com/arr-client/arr-client/issues/448) to
[#454](https://github.com/arr-client/arr-client/issues/454) (list below). The new requests read and wrote
as designed on Lidarr 2.0.7.3849 and 3.1.6.5079 in the cases run. This round also opened a release build
on an emulator, on most screens against 3.1.6.5079 and on a few against 2.0.7.3849. Lidarr stays **partly
verified**: no phone, no TalkBack, no 200% text, no dark theme, and the "Not run" list below applies.

Date: 2026-12-08, from about 02:29 UTC (the container clock). **How it was run**, in two parts:

- **Adapters**, as in round 1: throwaway Dart tests (not committed) with the app's real HTTP client behind
  the module's closed allow-list, into the module's real adapters. Results were read back by separate plain
  requests unless the row says otherwise. Code under test: main at **d22b8dd6**, and for the two import
  rows main at **60ad201c** ([#445](https://github.com/arr-client/arr-client/pull/445), merged while the
  round ran).
- **Emulator**: a release APK (x86_64) of **d22b8dd6**, signed with a throwaway key, on a headless Android
  36 emulator (`google_apis`, Pixel 6 profile), light theme, default text size, no TalkBack. Lidarr was
  added through the app's own screens. The screens were driven by script and looked at; what they showed
  was not compared with the server field by field.

Servers, all throwaway containers, removed afterwards: Lidarr **3.1.6.5079**
(`lscr.io/linuxserver/lidarr:3.1.6.5079-ls50`) and **2.0.7.3849** (`2.0.7.3849-ls153`), one qBittorrent
4.4.5 (`4.4.5-r3-ls230`) and nginx 1.31.10 as a fake Torznab indexer. Metadata came from Lidarr's real
service. Files were generated MP3 stand-ins. One album's release date (Burial, "Untrue") was moved ten
days ahead by editing the server's database, as a stand-in for an announced album.

#### Results of round 2: adapters

"Both" is 2.0.7.3849 and 3.1.6.5079.

| Area | Check | Versions | Result |
|---|---|---|---|
| Add | Add artists with monitor new albums all, new and none; the value reads back | Both | Pass |
| Add | Search result facts (artist type, disambiguation, genres, status, rating; album type, track count, genres, rating) equal the server's record | Both | Pass |
| Add | [#425](https://github.com/arr-client/arr-client/issues/425) again: an album added with a new artist, monitor "None", is still monitored after the refresh | Both | Pass for the album. The artist ends unmonitored, so the album is not in Wanted: [#450](https://github.com/arr-client/arr-client/issues/450) |
| Library | Tiles equal the raw records (tracks, files, albums, size, status, type, monitor new albums, metadata profile, path, links, rating); the thirteen sort keys both ways (the order of monitored status was only observed) | Both | Pass. An artist with 0 of 0 tracks sorts as 100% by track progress, as Lidarr counts it |
| Library | Quick filters (All, Monitored, Unmonitored, Missing, Continuing, Ended); filters on artist type, genre, metadata profile, quality profile and tag | Both | Pass |
| Library | Music statistics equal the sums of the server's artist list | Both | Pass |
| Library | An artist with only an announced album wanted | Both | 3.1: Unreleased. 2.0.7: the artist page and album read right, the artist tile reads Missing: [#452](https://github.com/arr-client/arr-client/issues/452) |
| Artist page | Albums equal the raw list, with types and secondary types (Live, Compilation, EP, Single; 32 Joy Division albums); an album with a date to come reads Unreleased | Both | Pass |
| Writes | Monitor new albums edited to none, new and all; the album row's switch off and on; the row's search (`AlbumSearch` completed) | Both | Pass: only the field or album chosen changed (3.1 also shows the new value in the artist copy inside `lastAlbum`) |
| Queue | Entries name the artist and album; a stalled and an import-failed entry read Needs attention, on the artist too ([#411](https://github.com/arr-client/arr-client/issues/411)) | Both | Pass. Covers are missing on 2.0.7: [#448](https://github.com/arr-client/arr-client/issues/448) |
| Queue | Interactive grab and Mark as failed; remove with block | Both; remove 3.1 only | Pass. On 2.0.7 the grabbed entry was not in the queue at that moment, so the removal was not run there |
| History | The event filters against the server for the same query, a quality filter, and the blocklist's protocol filter; `downloadImported` and `albumImportIncomplete` are named ([#428](https://github.com/arr-client/arr-client/issues/428)) | Both | Pass. Grabbed, Download failed, Imported, File renamed and File deleted had events; File retagged and Download ignored were compared as empty lists only |
| Wanted | Missing and Cutoff unmet, sorted by release date, title, artist and last searched, both directions, monitored and unmonitored: 32 lists per version equal the server's; Monitor selected off and on; the missing count | Both | Pass. 2.0.7 sends no search time, so every row reads "Never searched": [#449](https://github.com/arr-client/arr-client/issues/449) |
| Commands | Update all, RSS sync and Search all missing complete and show as running; a search for a selected artist | Both | Pass |
| Import | One file imported by hand (`ManualImport`); Recently added and Downloaded today show it | Both | Pass; no cover on 2.0.7 (#448) |
| Calendar | The next 30 days hold the announced album, Unreleased, with its cover | 2.0.7 | Pass. Not run on 3.1: a refresh had restored the real date |
| System | Status, health, disk space, root folders, running commands, scheduled tasks, updates, events by level with paging | Both | Pass. 2.0.7's update list marks none as installed |
| Bulk | The seven monitoring options on two artists (a third untouched); monitored off and on; Rename files (renaming on in the server; the names changed on disk); delete a track file | Both | Pass |
| Bulk | Delete two artists with neither option; delete with files and exclusion (folders gone, two exclusions) | Both | Pass. A bulk delete of an artist already gone answers 500, read as a server error |
| Import existing (60ad201c) | The folders offered are those of each root folder that are no artist's path; two artists added each keep the folder the server listed; a second add is a conflict; nothing on disk changed; a made-up folder name finds no artist | Both | Pass. Neither version sends `unmappedFolders`. One name had four artists; the test added the first, the screen's choice between them was not run |
| Import lists (60ad201c) | One Last.fm list made on the server: kind, automatic add, search, monitor, profile names and root folder | Both | Pass |

#### Results of round 2: emulator

| Screen | Versions | Seen |
|---|---|---|
| Add service | Both | "Connected to Lidarr 3.1.6.5079" and "Connected to Lidarr 2.0.7.3849" |
| Home, Lidarr page, Statistics, Status, Scheduled tasks, Updates, Events | 3.1 | Open and filled. Status says "No unmapped folders" although Lidarr reports none either way ([#453](https://github.com/arr-client/arr-client/issues/453)) and shows the package link as raw text ([#454](https://github.com/arr-client/arr-client/issues/454)) |
| Music library | Both | States, progress and quick filters. 3.1 shows posters; 2.0.7 sent no artist images, so placeholders |
| Artist page and album page | 3.1 | Open and filled. The link buttons push the albums about two screens down: [#451](https://github.com/arr-client/arr-client/issues/451) |
| Edit artist | 3.1 | Choosing another metadata profile and saving asks "Change the metadata profile?" ([#427](https://github.com/arr-client/arr-client/issues/427)); the change was then discarded |
| Selection and bulk delete | 3.1 | Edit, Monitoring, Rename files and Delete offered; Delete needs the tick. Two deletes of two artists each left the library and did not come back on a refresh; the artists could be added again afterwards |
| Queue, History, Blocklist | 3.1; queue on both | Named entries, event chips, a stalled entry with the Activity badge; no cover in the 2.0.7 queue (#448) |
| Wanted | Both | 3.1 shows a search time where there is one; 2.0.7 still reads "Never searched" after a search from the row (#449) |
| Calendar | 3.1 | Agenda opens; nothing in the next 30 days |
| Search and add | 3.1 | Artists and Albums results with facts; an artist added with the form; then "Already added" |
| Server commands | 3.1 | RSS sync asked first and ended "Done" |
| Interactive search and grab | 2.0.7 | Six releases; "Grab accepted", then the entry in the queue |

Seen and not filed: after a bulk delete, `GET artist` kept listing the deleted artists for 15 to more than
45 seconds on both versions (once for minutes on 2.0.7, until a restart), while `GET artist/{id}` answered
404. The app hides what it deleted until its next read; on the emulator no refresh showed them again. A
single delete updates the list at once. 2.0.7 also sent no `lastAlbum` or `nextAlbum` for most artists.

Defects of this round, ranked:

1. **Wrong data**: [#450](https://github.com/arr-client/arr-client/issues/450) (both versions),
   [#452](https://github.com/arr-client/arr-client/issues/452) and
   [#449](https://github.com/arr-client/arr-client/issues/449) (2.0.7).
2. **Missing artwork**: [#448](https://github.com/arr-client/arr-client/issues/448) (2.0.7).
3. **Usability and cosmetic**: [#451](https://github.com/arr-client/arr-client/issues/451),
   [#453](https://github.com/arr-client/arr-client/issues/453),
   [#454](https://github.com/arr-client/arr-client/issues/454).

#### Not run in round 2

- **A physical phone, TalkBack, 200% text, the dark and true black themes**, the arm64 and armeabi-v7a
  builds, and the release key.
- **Screens not opened**: Import existing artists and Import lists (not in the build that was installed);
  manual import; queue removal and Mark as failed; saving an edit; the monitored switches and album search
  buttons; the single delete of an artist, album or track file; the sort, filter and display sheets; the
  statistics drill-down; notifications and background checks; any screen of 2.0.7 beyond those in the table.
- **A failing album lookup** ([#426](https://github.com/arr-client/arr-client/issues/426)): the metadata
  service did not fail, so the fix was not exercised against a server.
- File retagged and Download ignored events with data; an announced album on 3.1's calendar; a real
  announced album (the date was edited).
- A download that transfers, a download client that is down, HTTPS, a proxy, libraries of any size, other
  versions, a real indexer and real audio.

### After round 2: merged without an emulator run

These were merged after the build that round 2 opened (d22b8dd6). **None was run on the emulator or on a
phone.** All have automated tests. What each pull request records as tried on a throwaway server:

| Change | Tried on a real server | Not tried on one |
|---|---|---|
| Rename and retag preview and run ([#446](https://github.com/arr-client/arr-client/pull/446)) | 3.1.6.5079: the previews and both commands recorded as fixtures, with four generated files; both commands completed | A run of the app itself; 2.0.7.3849 |
| Album facts, file cards, change of quality and of edition ([#456](https://github.com/arr-client/arr-client/pull/456)) | 3.1.6.5079: fixtures, and how Lidarr re-matches files after an edition change | A run of the app itself; any write on 2.0.7.3849 (its recorded reads are tested); release group and scene name |
| 2.0.7 covers, search time, waiting artist ([#458](https://github.com/arr-client/arr-client/pull/458)) | 2.0.7.3849: one new recording of a waiting artist; the other two fixes use the earlier recordings | The three fixed screens |
| Album added with monitor None ([#459](https://github.com/arr-client/arr-client/pull/459), [#450](https://github.com/arr-client/arr-client/issues/450)) | Both versions, by hand: the artist stays monitored and the album is in `wanted/missing` | A run of the app itself |
| Artist links, unmapped folders, package link ([#459](https://github.com/arr-client/arr-client/pull/459)) | Nothing new | All of it |
| **Search for it now** on an album add ([#462](https://github.com/arr-client/arr-client/pull/462)) | Both versions without an indexer: the three cases of an added album with search on, run with the app's own adapter through its allow list | The screen; a failed or lost search request |
| No album add during an artist's first scan ([#469](https://github.com/arr-client/arr-client/pull/469), [#463](https://github.com/arr-client/arr-client/issues/463)) | Both versions: the loss reproduced, then the app's own adapter refused a second album during the scan and found it already there afterwards | The screen. Monitoring an album during that scan is still undone by Lidarr |
| Artist poster with no listed image ([#466](https://github.com/arr-client/arr-client/pull/466)) | 2.0.7.3849: the server's answers at the poster address | The app showing it |
| Wrapping filter chips ([#457](https://github.com/arr-client/arr-client/pull/457)); the same network is not a change ([#465](https://github.com/arr-client/arr-client/pull/465)) | Nothing | A device |

### Round 3: the whole Lidarr module on `main`, against both versions

Verdict of round 3: **no crash, and two defects filed**: a manual import that replaces files can delete them and import nothing while the command reads
`Completed`, on both Lidarr 2.0.7.3849 and 3.1.6.5079 ([#593](https://github.com/arr-client/arr-client/issues/593), P1, because it can lose data), and a monitor option applied to an
artist that was set to None never turns the artist monitored again ([#594](https://github.com/arr-client/arr-client/issues/594), P3). Everything else read and
wrote as designed on Lidarr 2.0.7.3849 and 3.1.6.5079. Lidarr stays **partly verified**: this round ran the app's adapters, not a screen, a phone, an
emulator or a real indexer.

Date: 2026-12-10, from about 22:30 to 23:10 UTC (the container clock). **How it was run**: no emulator and no APK. The app's own code ran in throwaway Dart
tests (not committed): the app's real HTTP client (`InstanceHttpClient`, the `X-Api-Key` header) behind the module's closed allow-list client, into the real
`LidarrModule.probe`, `LidarrLibraryAdapter` (reads, `setMonitored`, `edit`, `applyMonitorOption`, `bulkEdit`, `delete`, `deleteFile`),
`LidarrLookupAdapter` (lookup, add, `importRoots`, `addExisting`, `importLists`), `LidarrCommandAdapter` (including the library commands),
`LidarrReleaseAdapter`, `LidarrQueueAdapter` (manual import included), `LidarrHistoryAdapter` (with its filters), `LidarrCalendarAdapter`,
`LidarrWantedAdapter` (its sorts), `LidarrSystemAdapter`, `LidarrFiles` (rename and retag, preview and run) and `LidarrAlbumEditor` (edition and quality).
No request left the module's allow-list. Results were read back from the server by a separate plain request unless a row says otherwise. Code under test:
main at **bfd5df28**, so every Lidarr pull request merged to that point (#446 to #508 among them) was in the code. The set-up of the servers, and the
recording of fixtures, were plain requests and `podman exec`, not the app.

Servers, all throwaway containers on one network, removed afterwards with their volumes and the network:

- **Lidarr 2.0.7.3849** (`lscr.io/linuxserver/lidarr:2.0.7.3849-ls153`, the newest 2.0.x; the app enforced a minimum of 2.0 during the round and raised it to 2.0.7 afterwards, on 2026-12-11; **2.0.0 to 2.0.6 were not
  run**) and **Lidarr 3.1.6.5079** (`3.1.6.5079-ls50`, the tested version and, on the day, the newest stable release; the prereleases 3.2.x and 4.0.0 were not
  run).
- **qBittorrent 4.4.5** (`4.4.5-r3-ls230`) for 2.0.7 and **qBittorrent 5.3.1** (`5.3.1_v2.1.3-ls490`) for 3.1. Lidarr 2.0.7.3849 **cannot sign in to
  qBittorrent 5.3.1** ("Authentication failure" when saving the download client); 3.1.6.5079 can. That is Lidarr's, not the app's, and it was seen only with these two versions.
- **nginx 1.31.10** as a fake Torznab indexer (one release, "Portishead - Dummy (1994) [MP3 320]") and as the host of one generated `.torrent` file, made of the
  five generated MP3 stand-ins (sine waves at 192 kb/s tagged as Portishead's Dummy). The data was already on the downloads folder, so qBittorrent
  completed each torrent at once; **no transfer over a network happened**.
- Lidarr's real metadata service answered the lookups. It failed some requests during the round ("Invalid response received from LidarrAPI", seen in Lidarr's
  log for an album lookup of "four tet" and "Nils Frahm").
- Two artists were added first (Portishead, with the five files; Burial, with none); the other artists below were added by the round itself. "Rename
  tracks" was **off**, as Lidarr ships it, until the rename rows.

#### Results of round 3

"Both" is 2.0.7.3849 and 3.1.6.5079.

| Area | Check | Versions | Result |
|---|---|---|---|
| Connect | The probe reads the name and version | Both | Pass: `Lidarr`, `2.0.7.3849` and `3.1.6.5079`, neither newer than tested |
| Connect | A wrong key; a closed port; the address of the server's own web page (a path of the UI); the base address `/api/v1` | Both | Pass: `AuthFailed`, `Unreachable`, `ProxyInterception`, `WrongService`. A non-Lidarr JSON answer was not run |
| Library | Every artist equals the server (name, monitored, track files, tracks, albums, size on disk); states read Partly downloaded for 5 of 45 tracks and Missing for 0 of 30 | Both | Pass. 3.1 lists four images for an artist and the poster address carries `lastWrite`; 2.0.7 lists none and the app builds the poster address |
| Library | The albums of each artist equal the raw list (title, type, monitored, track files, tracks); an album's tracks and track files (quality MP3-192, codec, bit rate, sample rate, size); an album's genres, 20 editions, duration; the root folder, 3 quality profiles, 2 metadata profiles; an unknown artist reads NotFound | Both | Pass |
| Lookup | "portishead": 3 artists and 10 albums; `lidarr:<id>` finds the artist held (one existing reference); the add options offer the seven monitor options and the three choices for new albums | Both | Pass. One run on 3.1 returned the 3 artists and **no albums** while Lidarr's album lookup failed in its metadata service: the app showed what it had. The same term gave 10 albums on the next run |
| Add | An artist with each monitor option: All 5 of 5 albums monitored; Future 0 of 14; Missing 6 of 6; Existing 0; First 1 of 19; Latest 1 of 12; None 0 of 12 and **the artist unmonitored**; each with Monitor new albums "all" and the folder under the root | Both | Pass. Adding the same artist again is a `Conflict` |
| Add | An album of a new artist (Kraftwerk, Autobahn): the album and the artist are monitored; a second album of that artist while Lidarr scans it is refused (`NotReady`, [#469](https://github.com/arr-client/arr-client/pull/469)); after the scan only that album is monitored (1 of 10) | Both | Pass |
| Import existing | The folders of the root offered are the two not held by an artist; a folder name finds ten artists; adding Nils Frahm with the folder the server listed keeps `/music/Nils Frahm/` and monitor None; the folder leaves the list | Both | Pass. Import lists: **none existed**, so the read returned an empty list; the mapping of a real list was run in round 2 |
| Monitoring | The artist switch off and on; an album's switch off and on | Both | Pass |
| Monitoring | The seven monitor options on one artist with two albums: None 0 of 2, Existing 0, Missing 2, Latest 1, First 1, Future 0, All 2 | Both | Pass for the albums. **The artist was unmonitored by None and stayed so after every other option** ([#594](https://github.com/arr-client/arr-client/issues/594)) |
| Edit | A quality profile and a tag change only those fields (3.1 also shows `lastAlbum` changing, the artist copy inside it); changing them back leaves the record equal to the one read before; Monitor new albums all, none and new read back | Both | Pass |
| Bulk edit | Quality profile and a tag added to two artists, then removed | Both | Pass |
| Commands | Refresh, rescan, artist search and album search complete; Update all and RSS sync from the library commands complete; the running list is empty afterwards; the missing count is 3. **Search all missing was not run** | Both | Pass |
| Release | Interactive search of an album: one release, MP3-320, no rejection, from the fake indexer | Both | Pass |
| Grab | A grab whose torrent file Lidarr cannot read is answered 500 ("The hash root is missing for file ...") and read as a `ServerError`; with a valid torrent the grab is accepted, the entry is in the queue and `grabbed` is in the history | Both | Pass. What the screen says for the 500 was not run |
| Queue | A completed entry reads importPending, then **import blocked** with "Has missing tracks" (five times), severity warning, needs a manual import; Remove with client and blocklist empties the queue, adds one blocklist entry and the removal also deletes the downloaded files; unblocking empties the blocklist | Both | Pass |
| History | After a grab, a removal and Mark as failed: grabbed, failed and importIncomplete events; the history of an album and of an artist; since a date; the seven kinds as filters (grabbed 1, failed 2 and so on) and 38 qualities to filter by | Both | Pass |
| Manual import | Five candidates, each matched to the artist, album and track, rejection "Has missing tracks", 38 qualities to choose; tracks chosen by hand and reprocessed; the import: 3.1 "Manually imported 5 files", the album's files 5 to 10, `downloadImported` and five `imported` events, the queue entry gone; 2.0.7 the same with the message `Completed` | Both | Pass. In two runs Lidarr's reprocess **answered other tracks than the ones sent** (or none, "Has unmatched tracks") when the album already had files; the app marks that as overruled and cannot import |
| Manual import | Files that replace the files of tracks that already have one, with file names already taken in the artist folder | Both | **Finding** [#593](https://github.com/arr-client/arr-client/issues/593): on 2.0.7 the five old files were deleted, none was imported (`DestinationAlreadyExistsException`), the command read `Completed`, the album went from 10 to 5 files. The builder of the fix reproduced the loss on 3.1.6.5079 too: five files deleted, none imported, and 3.1.6.5079 answered "Manually imported 5 files". The server's own message cannot be trusted. In this release the app warns before sending (how many chosen tracks already have a file, and name collisions) and reports after the command ("deleted N files and imported none") for music and books; it does not prevent the loss, and the after-check compares file ids, so it cannot see a loss if a rescan adds files meanwhile. Readarr's book path is covered by a fake only |
| Wanted | Missing sorted by release date, title and artist (3.1 also by last search), monitored; unmonitored shows 2 albums; Cutoff unmet is empty | Both | Pass. 2.0.7 sends no search time and the app offers three sorts there |
| Calendar | All dates with unmonitored: 5 albums; the coming week: none; recently added: none (before any import) | Both | Pass. An announced album was **not** made this round |
| Rename | Renaming is refused while Lidarr's Rename Tracks is off (`RenamingRefused`); with it on, the preview lists 5 files with the names Lidarr would give; renaming two files changed their names on disk; the preview then lists 3 | Both | Pass |
| Retag | The tag scrub setting reads off; the preview lists the files with their tag changes; retagging two files empties them from the preview | Both | Pass |
| Edition | Choosing another of the 20 editions: the album has **no linked file at once** (5 to 0); choosing the first back: the files were linked again within 2 seconds, 5 of 5 on 3.1 and 3 of 5 on 2.0.7 (the other two had been matched to other tracks by hand earlier) | Both | Pass as documented in the decision of [#416](https://github.com/arr-client/arr-client/pull/456); a read made at once shows no files |
| Quality | A track file's quality set to FLAC reads FLAC, the path and size are unchanged; set back to MP3-192 | Both | Pass |
| Delete | A track file: gone from the server and from the disk. An artist with neither option (folder kept), with files (folder gone), with the exclusion (one more on the list; an artist can still be added by hand). An album: the count falls by one | Both | Pass |
| System | Status, root folders, running commands (39 and 42), scheduled tasks (10), updates (5; 2.0.7 lists 3.1.6.5079 as available), events (50), health (none on 3.1; "New update is available" on 2.0.7), disk space (2) | Both | Pass |

Seen and not filed: Lidarr 2.0.7.3849 lists the folders of `/` for `filesystem?path=/music` (no trailing slash) and the folders of the music folder for
`/music/`; the app adds the slash and was not affected.

#### Not run in round 3

- **Every screen, the release build, an emulator and a phone**; TalkBack, 200% and 300% text, the dark and true black themes. The device checklist below
  is the list of what a person has to run.
- **A real indexer and a real download**: the torrents were complete on disk before Lidarr saw them, so a download that transfers, a slow one, a failed one,
  a download client that is down, and Lidarr's decision on real releases were not seen.
- **An announced album** (Unreleased, the calendar's coming up, Home's Upcoming), notifications and the background checks, Home.
- **Versions**: 2.0.0 to 2.0.6, the 2.x lines between 2.0.7 and 3.1.5, 3.2 and 4.0 prereleases, and a Lidarr below 2.0.
- **Connect**: HTTPS, a self-signed or changed certificate, a proxy or a sub-path, basic authentication, a slow or cut answer, a restart, a locked database,
  a non-Lidarr JSON answer.
- **Manual import**: the replacement of files on 3.1, a mix of releases of one album, a folder of many files, the recycle bin set, files of two artists.
- **Library commands**: Search all missing. **Import lists** with real data, and a Lidarr with an artist of 500 or more.
- **Real audio**: bit depth, lossless files and the quality cutoff flag of a file, a release group and a scene name.
- **Notifications and Home** use the same adapters as the history, queue and health reads above and were not run as features.
