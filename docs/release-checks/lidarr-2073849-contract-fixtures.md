## Lidarr 2.0.7.3849 contract fixtures

Recorded on 2026-12-07 (UTC) for [#414](https://github.com/arr-client/arr-client/issues/414), from a
throwaway container of `lscr.io/linuxserver/lidarr:2.0.7.3849-ls153` with a throwaway qBittorrent 4.4.5, an
nginx serving a fake Torznab feed and a made-up torrent, and generated MP3 stand-ins; the real metadata
service answered the lookups. Every body was sanitised with `tool/sanitize_fixture.dart` and is in
`packages/modules/lidarr/test/fixtures/2.0.7.3849` (68 files). The containers, volumes, network and the
images were removed afterwards.

One of the files, `artist_waiting_unreleased.json`, was recorded later, on 2026-12-08 (UTC), for
[#452](https://github.com/arr-client/arr-client/issues/452), from another throwaway container of the same
image: one artist added with the monitor option Latest, then the release date of the monitored album moved
ahead by editing the server's database, as a stand-in for an announced album. It is the artist list after a
restart, sanitised the same way; the container was removed afterwards.

`packages/modules/lidarr/test/contract/versions_test.dart` runs the module's adapters over those
recordings: the probe; the library (artists, albums, tracks, files, root folders, profiles, tags); search
and lookup by id; the queue and its manual import (candidates, choices, reprocess, import); history, the
history of an artist and of an album, history since, the blocklist; the calendar; Wanted (missing and
cutoff); health and disk space; the releases of an album and of an artist; and every write the module
makes (add of an artist and of an album of a new artist, edit, set monitored, the bulk editor, the seven
monitor options, delete of an artist and an album with each flag, delete of a track file, queue removal
and grab, mark failed, unblock, grab a release, each command). Every request passes the module's
closed allow-list, and each write is compared with the body the 3.1.6.5079 tests expect.

Differences between 2.0.7.3849 and 3.1.6.5079 seen in the recordings, none of which breaks the app:

- In `artist.json` and `artist_1.json` an artist has no `lastAlbum` and no `nextAlbum`; the artist page leaves
  the two facts out (the reader already treats them as optional). `artist_waiting_unreleased.json` has both.
- An album has no `lastSearchTime` (the field is read as absent) and carries `grabbed`, which 3.1.6 does
  not; a Wanted list sorted by `lastSearchTime` is accepted by 2.0.7.3849 and answers 200.
- A queue entry has no `added`, `trackFileCount`, `trackHasFileCount` or
  `downloadClientHasPostImportCategory`; the queue details leave the added time out.
- A history event's `data` has fewer keys (`indexerFlags`, `message`, `reason`, `releaseGroup`,
  `releaseSource`, `size` seen on 3.1.6 only); a release has no `indexerFlags`, `releaseGroup`; a track
  file has no `indexerFlags`; a quality definition has no `preferredSize`; the system status has no
  `isContainerized`.
- A command body carries `completionMessage`, which the 3.1.6.5079 recordings do not; the reader does not
  use it.
- Adding an album that the server already holds answers 409 with `{"message": "constraint failed ..."}`
  (a unique constraint on `ForeignAlbumId`), where 3.1.6.5079 answers 400 with an `AlbumExistsValidator`
  refusal; both read as a conflict.
- Adding an artist with a root folder the server does not hold is accepted by 2.0.7.3849 (201, the
  folder is made); 3.1.6.5079 refuses it with `RootFolderExistsValidator`. The app only sends the root
  folders the server listed.
- A refused monitor option and a refused `monitor` in an add answer 400 in the problem details form on both
  versions, and the module reads both as a refusal.
- The stored artist has an empty `images` list in this recording (the image service had no art for it), so
  the artist has no cover; lookups carry images. This is the state of the server, not a difference of the
  version, and the reader shows no cover without failing.
- Unknown ids answered as on 3.1.6.5079: 404 for an artist, a command, the history of an artist and the
  track files of an album; 500 "Expected query to return 1 rows but returned 0" for the editor, the studio
  and the bulk delete. The sanitiser redacts that message, so the recordings cannot carry it.

Round 3 (2026-12-10 UTC, [#414](https://github.com/arr-client/arr-client/issues/414)) recorded new bodies from a throwaway container of the same image, with a
qBittorrent 4.4.5 and a fake Torznab indexer, sanitised with `tool/sanitize_fixture.dart` and never written by hand, for what the 2.0.7.3849 set did not
have: `rename_preview_artist` and `rename_preview_empty`, `retag_preview_artist` and `retag_preview_empty`, `rename_command_files` and
`retag_command_files` (the commands of [#446](https://github.com/arr-client/arr-client/pull/446)), `trackfile_editor_accepted` (the answer of the quality
write of [#456](https://github.com/arr-client/arr-client/pull/456)), `system_task`, `update_list`, `log_info` and `command_list` (the system screens), and
`importlist` (empty). `packages/modules/lidarr/test/contract/recorded_2_0_7_files_test.dart` reads each through the module's adapters. 3.1.6.5079 already
had every one of these (recorded for the pull requests named), and no new recording of it was needed. The containers, volumes and the network were removed
afterwards.

Not recorded and not claimed: a queue entry that downloads (the torrents had no peers), a failed or a
blocked download client, history pages past one, the event kinds retagged, renamed and ignored, cutoff-unmet
albums (the recording has none), an album that was really announced (the one with a release date to come was
made by editing the database), Lidarr 2.0.0 to 2.0.6, a Lidarr between 2.0.7 and 3.1.6, and every screen,
emulator or phone.
