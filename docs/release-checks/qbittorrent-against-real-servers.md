## qBittorrent against real servers

Verdict of round 1: **no crash, no data lost and no wrong answer in the app's requests, on qBittorrent 4.4.3.1, 4.4.5, 5.0.4, 5.1.4, 5.2.0 and
5.3.1. One limit was found and filed ([#622](https://github.com/arr-client/arr-client/issues/622), P3): a list of more than about 42,000 torrents
cannot be read.** qBittorrent stays **partly verified**: this round ran the app's adapters against six real qBittorrent servers; it opened no
screen, used no phone, and no torrent was downloaded from a peer. The app is read only for qBittorrent (decision of 2026-12-11), so nothing was
written by the app, and nothing here tests a write.

Date: 2026-12-11 and 12 (UTC; the containers' clock showed 2026-12-12, about 01:05 to 02:15). **How it was run**: no emulator and no APK. The app's
own code ran in throwaway Flutter tests (not committed): `InstanceSession` (the real sign-in with `QbittorrentSessionHandler`, the session cookie
stored in an in-memory profile database and replayed) over `InstanceHttpClient`, behind the module's allow-list client (`AllowListClient` with
`test/allow_list.dart`, which refuses any request that is not listed). Through it ran `probe`, the real `TorrentFeed` (`sync/maindata` with a kept
`rid`), `QbittorrentProgressAdapter` (`progress()` and `summary()`), the health and disk space reads, `TorrentDetailReader` (properties, files and
trackers), the API key kind, and `matchProgress`, the join of a library service's queue row with a torrent. Code under test: main at **2752ff25**. The
system pages (status, build and log, [#588](https://github.com/arr-client/arr-client/issues/588)) were not on main yet when they were run; they were run from the head of
pull request #603 (9d1a95d2), in a scratch copy of its tree, and #603 has since been merged into main. Setting the servers up (preferences, adding, rechecking and stopping torrents,
moving, making files unreadable, restarting, the API key) and reading the raw answers for comparison were plain `curl` and `podman exec`, not the app.
Each server was published on `127.0.0.1` only, because the app needs to reach it; DHT, peer exchange, local peer discovery, UPnP and a random port
were turned off, and anonymous mode on, so that nothing left the machine.

Servers, all throwaway containers of `lscr.io/linuxserver/qbittorrent`:

| Version | Image tag | Web API | Run as |
|---|---|---|---|
| 4.4.3.1 | `4.4.3` | 2.8.5 | an older 4.4 image |
| 4.4.5 | `4.4.5-r3-ls230` | 2.8.5 | the minimum named in the matrix and the dev stack's `qbittorrent-4` profile |
| 5.0.4 | `5.0.4` | 2.11.2 | first 5.x (states `stopped*`) |
| 5.1.4 | `5.1.4` | 2.11.4 | |
| 5.2.0 | `5.2.0` | 2.15.1 | first with an API key and a 401 for a wrong password |
| 5.3.1 | `5.3.1_v2.1.3-ls490` | 2.16.2 | the tested version and the dev stack's default (`latest` is the same 5.3.1) |

**No server below 4.4 and none newer than 5.3.1 was run**: the project's image has no 4.3 or older tag, and no 5.4 or later one. `5.1.0` and `5.1.2`
were pulled and not run. The refusal of an older version was run against a small stand-in server that signs in and answers `v4.3.9`, not against
qBittorrent.

Content: made-up torrents of random bytes (1, 2, 3, 5, 150 MiB and a 4 GiB sparse file), with a tracker that refuses connections, so that no
peer could ever be found; a magnet link with no source; and, for the scale checks, 42,609 torrents of 16 KiB with made-up hashes, added stopped.
Eight to ten torrents on every server, in the states below.

Containers, volumes, the network and the scratch files were removed afterwards.

### Results

"4.4" is 4.4.3.1 and 4.4.5; "5.0 and 5.1" is 5.0.4 and 5.1.4; "5.2 and later" is 5.2.0 and 5.3.1. **Answer** is how long the app's read took.

| Area | Check | Versions | Result |
|---|---|---|---|
| Connect | `probe` with the right user name and password: product, version, "not newer than tested" | all six | Pass: `v4.4.3.1`, `v4.4.5`, `v5.0.4`, `v5.1.4`, `v5.2.0`, `v5.3.1` accepted; 71 to 141 ms with the sign-in, 4 to 7 ms with the stored cookie |
| Connect | A wrong password | 4.4, 5.0 and 5.1 | Pass: `AuthFailed` (qBittorrent answers `200` with the text `Fails.`) |
| Connect | A wrong password | 5.2 and later | Pass: `AuthFailed` with the hint about the credentials or the host name (qBittorrent answers `401 Unauthorized`; the earlier versions answer `200 Fails.`) |
| Connect | A closed port; the web page of another program (`200`, HTML); an HTML `404`; a sub-path with nothing behind it (`/qbittorrent`, qBittorrent answers `404 Not Found` as text) | all six | Pass: `Unreachable` (5 to 12 ms), `ProxyInterception`, `WrongService`, `WrongService` |
| Connect | A server below the minimum | stand-in | Pass: `UnsupportedVersion`, version 4.3.9, minimum 4.4. **Not run against a real qBittorrent below 4.4** |
| Connect | The API key kind with a wrong key (`Authorization: Bearer`; qBittorrent answers `403 Forbidden`) | all six | Pass: `AuthFailed` for the API key |
| Connect | The API key kind with a real key (`app/rotateAPIKey`, 5.3.1 only; the endpoint answers `404` on 5.1.4) | 5.3.1 | Pass: probe and a read of 12,010 torrents with no sign-in and no cookie |
| Connect | The host-name check (qBittorrent's domain list set to another name) | all six | Pass: `401 Unauthorized` on the sign-in, `AuthFailed` with the hint; a request with the listed `Host` is answered. The API was locked from the app until the `Host` header was set by hand |
| Connect | The CSRF check: a request with another site's `Origin`, then another site's `Referer`, and with neither (the app sends neither) | all six | Pass: `401` for each foreign header; `200` with neither |
| Connect | An IP ban: the failure limit set to 1, one wrong password, then the right one (two sign-ins only) | 4.4.5, 5.3.1 | Pass: the second answered `403 Your IP address has been banned after too many failed authentication attempts.`; the app: `AuthFailed` with the "sign-in refused" hint. A restart of the container cleared the ban. **Not run on the other four**, and the ban was never provoked at the default limit of 5 |
| Sign in | The cookie: `SID` (4.4, 5.0 and 5.1; `200 Ok.`) and `QBT_SID_<port>` with an expiry (5.2 and later; `204` and no body) | all six | Pass: stored and replayed, one sign-in then the stored cookie |
| Sign in | A restart of the server with the old cookie held | all six | Pass: the next read got `403`, signed in again by itself (a new cookie) and answered in 71 to 122 ms |
| Sync | The first read with `rid` 0, then a read with the kept `rid`, nothing changed | all six | Pass: 8 to 10 torrents, first 95 to 175 ms; second 3 to 13 ms; on 4.4.5 and 5.3.1 the empty answer is `{"rid":2}` (9 bytes) |
| Sync | A torrent added (a magnet link), then deleted | all six | Pass: the partial answer added one row (counts changed), the next removed it (`torrents_removed`) |
| Sync | The server's own `rid` rules, by curl | all six | A new session asking for `rid` 57 gets `full_update` and `rid` 1. On 5.x the `rid` grows by one on every answer and a request that is not for the last one answered gets `full_update`; the same check with an old `rid` was not made on 4.4. The app only asks for the last `rid` it was given, and it takes `full_update` as a new list |
| Sync | Two readers with one cookie (a second `rid` 0 request between two reads) | 5.3.1 | The next read of the first reader got a full answer, which the app handles. The app has one reader per instance, so this does not happen in it |
| Scale | 1,009 torrents, first read and a read with nothing changed | 5.3.1 | 1.6 MB, 268 to 294 ms; 4 to 10 ms |
| Scale | 1,009 torrents | 4.4.5 | 531 ms; 117 to 119 ms |
| Scale | 5,009 torrents | 5.3.1 | 8.0 MB, 974 ms; 11 to 12 ms |
| Scale | 5,009 torrents | 4.4.5 | 5.5 MB, 1.7 s; **530 to 946 ms for an answer with nothing changed** |
| Scale | 20,009 torrents | 5.3.1 | 31.9 MB, 4.8 s; 7 to 13 ms |
| Scale | 20,009 torrents | 4.4.5 | 22.0 MB, 7.9 s; **2.7 to 3.3 s for an answer with nothing changed** (the server's own time: 2.2 to 2.6 s for the 9 bytes) |
| Scale | 41,009 torrents | 5.3.1 | Pass, near the limit: 65.3 MB (62.3 MiB), 13.7 s; 6 to 11 ms after |
| Scale | The 64 MiB limit: 42,609 torrents | 5.3.1 | **Fails**: the first answer is over 64 MiB, the read ends as `MalformedResponse` after about 10 s, and the next read starts again from `rid` 0 and fails the same way ([#622](https://github.com/arr-client/arr-client/issues/622)). The size is 1,593 bytes per torrent with these short names, so the threshold is about 42,100 torrents; real names, paths, categories and tags make it earlier. 4.4.5 sends 1,101 bytes per torrent (about 61,000 torrents); not reached there |
| Torrent | Properties, files and trackers of every torrent | all six | Pass: all answered and read; a magnet link with no metadata has no file and three trackers (DHT, PeX, LSD); a tracker that refuses has the status "not working" and the message `Connection refused` or `timed out` (5.x), 4.4 sends no message and the status "updating" |
| Server state | The connection status | all six | Pass: `connected` or `firewalled` (it changed by itself and after a restart), on every version. **`disconnected`** was made by naming a network interface that does not exist, on 4.4.5 and 5.3.1, and read as such with the health warning "disconnected" |
| Server state | Free disk space | 4.4.3.1, 4.4.5, 5.0.4, 5.1.4, 5.2.0 | `free_space_on_disk` is `-1`: the app shows no free space and no Disk space row. 5.3.1 sends a number (about 500 GB) and the app shows it |
| Server state | Speed limits, the share ratio | all six | Pass: limits `0` read as none; the ratio `-` of 4.4.5 with nothing uploaded is read as none, the others as `1.46`, `1.55`, `1.63`, `1.69`, `3.11` |
| States | `stalledDL`, `stalledUP`, `metaDL`, `downloading` (a magnet with a tracker, in the queue test), `error`, `missingFiles` | all six | Pass: each in its colour group and in words: 1 downloading (metadata), 3 or 4 stalled, 1 or 2 completed, 1 error and 1 missing files counted as errors, in the summary |
| States | **Paused against stopped**: `pausedDL` and `pausedUP` | 4.4 | Pass: counted under "Paused or stopped" (`pausedUP` as completed, paused) |
| States | `stoppedDL` and `stoppedUP` | 5.0 and later | Pass: the same. A `paused=true` on add is ignored by 5.x (the parameter is `stopped`); that is not the app's concern |
| States | `checkingUP`: a 4 GiB file rechecked | 4.4.5, 5.3.1 | Pass: seen for about 2 s, read as "checking" (grey), not counted in a group |
| States | `moving`: the 4 GiB file moved to another file system | 4.4.5, 5.3.1 | Pass: seen for 1.5 to 2 s, read as "processing" (grey); on 5.3.1 the save path still showed the old folder while it moved |
| States | `queuedDL` (queueing on, three active) | all six | Seen while the torrents were added; not counted in a group, as designed. Queueing was turned off for the rest |
| Join | The queue row of a library service matched with the torrent by hash | 5.3.1 with Sonarr 4.0.20.3014 and with Radarr 7.0.3.10918; 4.4.5 with Sonarr 5.0.0.3041 | Pass: the services send the hash in upper case (`downloadId`), qBittorrent in lower case; `matchProgress` found the torrent for either case and none for an unknown id; the state was "downloading" |
| System | `app/version`, `app/webapiVersion` and `app/buildInfo` through the status page's adapter | all six | Pass (from #603): the version, the Web API and Qt, libtorrent, Boost, OpenSSL and zlib; `platform` is missing before 5.0 and the page copes |
| System | `log/main`: the first page and the next, and "warnings and errors" | all six | Pass: 36 to 54 entries, 14 to 32 ms for the first page (the answer was 3.6 to 6.3 KB); time stamps in milliseconds on 4.4 and seconds on 5.x; addresses in a line replaced ("WebAPI login success. IP: [redacted][redacted]"); the "File error alert" and "Failed to restore torrent" lines read as warnings |
| System | A log of 12,055 entries (1.2 MB) | 5.3.1 | Pass: 295 ms for the first page; the app keeps the newest 2,000 and says the log was cut. **The "warnings and errors" filter then showed none, because the older warnings were outside the 2,000**: the cut notice is what tells the reader |
| Secrets | The diagnostic log after a refused sign-in and a banned one | 4.4.5, 5.3.1 | Pass: one entry ("HTTP post failed: Forbidden, status 403"); no password, no address |

**Which Servarr can sign in to which qBittorrent** (the "Test" of a qBittorrent download client entry, from a throwaway container of each, on one
podman network; user name and password):

| Servarr | qBittorrent 4.4.5 | qBittorrent 5.3.1 |
|---|---|---|
| Sonarr 4.0.20.3014 | Pass | Pass |
| Sonarr 5.0.0.3041 | Pass | Pass |
| Radarr 7.0.3.10918 | Pass | Pass |
| Lidarr 3.1.6.5079 | Pass | Pass |
| Readarr 0.4.18.2805 | Pass | **Authentication failure** ("Please verify your username and password": the password was right; the cause was not investigated) |
| Lidarr 2.0.7.3849 | Pass (Lidarr round 3, not run again) | **Cannot sign in** (Lidarr round 3, not run again) |

Sonarr 4.0.0.748 could not sign in to 5.3.1 either, as found in the Sonarr work. Observed: every Servarr listed signed in to 4.4.5; to 5.3.1 the ones marked Pass signed in and Readarr 0.4.18.2805 did not. A magnet link with no tracker is refused by Sonarr ("Magnet not supported by download client. Magnet Links without trackers not supported if
DHT is disabled") when qBittorrent's DHT is off; the releases of the queue test had a tracker address.

Defects of this round, ranked (data loss, wrong data, crash, missing feature, cosmetic): **none in the app's requests.** One limit was filed:

1. **A very long list cannot be read** ([#622](https://github.com/arr-client/arr-client/issues/622), P3): over about 42,000 torrents (fewer with real names)
   the first answer is over 64 MiB. The app now says "This list is too large to read" and stops repeating the download until you tap Retry
   (decision [2026-12-14-qbittorrent-list-too-large](../decisions/2026-12-14-qbittorrent-list-too-large.md), #622). Nothing is wrong or lost; the list is not shown.
   The slowness of 4.4.x (2.2 to 3.3 s for each read of 20,009 torrents, felt from a few thousand) is the server's and is unchanged.
2. A reported claim was withdrawn: it looked as if the torrent's error reason ("error" text) were never read, but the reason exists from Web API 2.17.0,
   newer than the 2.16.2 of qBittorrent 5.3.1, as the [parity document](../product/qbittorrent-parity.md) says; no tested version sends it
   ([#621](https://github.com/arr-client/arr-client/issues/621), closed).

Two documents said less than is now known and are corrected: the wiki's size limit (about 42,000 torrents with the shortest names, fewer with real ones),
and the Getting-started note on which Servarr cannot sign in to 5.x (Readarr 0.4.18 as well).

### Not run in round 1

- **Every screen, the release build and any device**: this round ran adapters, not widgets. Nothing was looked at: not the Torrents board and its chips, sort
  and search, the torrent screen and its three tabs, the qBittorrent page (its Home tile no longer applies, discovery-first slice 6), the Health and Disk space rows, the status and log pages, nothing
  at 200% or 300% text, in a dark theme or with TalkBack.
- **A real download**: no torrent was downloaded from a peer. The seeding, checking and moving torrents were local data; the downloading ones were made-up
  torrents with a tracker that refuses and a magnet link with no source. Not run: real speeds, an ETA that moves, a ratio that grows, a private tracker
  that sends its own message, a torrent with a hybrid (v2) hash, a torrent of many files, categories and tags on torrents (none was set), and
  `forcedDL`, `forcedUP`, `uploading`, `allocating`, `queuedUP` and `checkingResumeData`.
- **Versions**: nothing below 4.4.3.1 (4.3 and older have no image; the refusal was run against a stand-in) and nothing between the six that were run (4.4.0 to
  4.4.2 and 4.4.4, 5.0.0 to 5.0.3, 5.1.0 to 5.1.3 and 5.1.5 onward, 5.2.1 onward) or after 5.3.1. **Web API 2.17.0 and later**, which send the error reason of
  a torrent and a `WWW-Authenticate` challenge for a wrong API key, was not available.
- **Connect and failures**: HTTPS, a self-signed or changed certificate, basic authentication, a reverse proxy with a sub-path set in qBittorrent, a slow or cut
  answer, a ban at the default limit, a ban on four of the six, a "Bypass authentication for clients on localhost", an API key on 5.2.0, and the key's rotation
  while the app holds one.
- **Scale**: a real library of thousands of torrents with real names, categories and tags; the answer size with those; the phone's time and memory to
  read 40,000 torrents (the measures above are the server's and the adapter's, on a PC).
- **The queue rows of Lidarr and Readarr** against qBittorrent (only their sign-in was tried), and the app's own queue screens.
- **Notifications**: qBittorrent gives none ([#587](https://github.com/arr-client/arr-client/issues/587) is open and undecided).
- **What the app does not offer**: every write, which the decision of 2026-12-11 excludes.

What only a person or a device can check (a physical phone, TalkBack, a real downloading qBittorrent, the release-key update path) is, as for the other
services, not claimed by anything in this section ([the list](sonarr-against-real-servers-t082.md#sonarr-what-is-left-for-the-owner)).
