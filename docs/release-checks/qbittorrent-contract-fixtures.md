## qBittorrent contract fixtures

New recordings, made from the containers above on 2026-12-11 and 12 (UTC), sanitised with `tool/sanitize_fixture.dart`, never written by hand:

- **qBittorrent 4.4.5** (`packages/modules/qbittorrent/test/fixtures/4.4.5`): `maindata_states` (a torrent in each of `stalledDL`, `stalledUP`, `metaDL`,
  `pausedDL`, `pausedUP`, `error` and `missingFiles`), `maindata_stopped`, `maindata_disconnected` (connection status `disconnected`),
  `maindata_checking` (`checkingUP`), `maindata_moving` (`moving`) and `trackers_unreachable`.
- **qBittorrent 5.0.4** (new folder) and **5.1.4**: `maindata_states`, `maindata_stopped` (`stoppedDL` and `stoppedUP`), `properties_complete`,
  `properties_waiting`, `files_complete`, `files_waiting` and `trackers_unreachable` (5.0.4 also `app_version` and `app_webapi_version`).
- **qBittorrent 5.3.1**: `maindata_states`, `maindata_stopped`, `maindata_disconnected`, `maindata_checking`, `maindata_moving` and `trackers_unreachable`.
- The three tracker messages (`Connection refused`, `timed out` and `skipping tracker announce (unreachable)`) are fixed texts of libtorrent and were added
  to the closed list of `tool/fixture_allow_list.dart` (the field `msg`, with a test); any other message is still replaced. A tracker's own address
  (for example the machine's addresses in the endpoint list of 5.x) is replaced by a placeholder. `packages/modules/qbittorrent/test/contract/recorded_round_test.dart`
  reads each recording through the module: the counts, the connection, the health warning, the states, the details of 5.0.4 and 5.1.4, and the trackers.

Not recorded and not claimed: a torrent with an error text (no tested version sends one), `forcedDL`, `forcedUP`, `uploading`, a list of thousands, the
status and log pages of 5.0.4, 5.1.4 and 5.2.0 (those of 4.4.5 and 5.3.1 were recorded with #588), and anything from a phone.
