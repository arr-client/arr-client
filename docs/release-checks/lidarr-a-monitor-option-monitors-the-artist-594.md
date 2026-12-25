## Lidarr: a monitor option monitors the artist (#594)

The fix is in v0.9.0-beta.1. Recorded on 2026-12-13 (UTC) for [#594](https://github.com/arr-client/arr-client/issues/594), over plain HTTP
(`X-Api-Key`, no app code) against two throwaway containers: Lidarr **2.0.7.3849**
(`lscr.io/linuxserver/lidarr:2.0.7.3849-ls153`) and **3.1.6.5079** (`3.1.6.5079-ls50`), each with one artist
added from Lidarr's own metadata service (Portishead, three albums, monitor All). The containers, volumes and
the 2.0.7 image were removed afterwards. Not run: any other version, an artist with files, and the app on a
screen.

What Lidarr's source says (read, not run; `v2.0.7.3849` and the current default branch, the controller
`AlbumStudioController.UpdateAll` and `AlbumMonitoredService.SetAlbumMonitoredStatus` are the same in both):
the body is `{"artist": [{"id": n, "monitored": bool?}], "monitoringOptions": {"monitor": ...}, "monitorNewItems": ...}`.
A `monitored` in an artist element sets that artist's monitored flag; then, whatever it said, the option `none`
sets the artist to unmonitored; the albums follow the option; the artist is saved. Lidarr's own page sends
`monitored` only when its toggle is changed.

Raw requests and what the server read back (identical on both versions):

| Request body (`POST /api/v1/albumstudio`, answer 202 `{}`) | Artist read | Albums monitored |
|---|---|---|
| artist monitored at the start | `monitored: true` | 3 of 3 |
| `{"artist":[{"id":1}],"monitoringOptions":{"monitor":"none"}}` | `monitored: false` | 0 of 3 |
| then `{"artist":[{"id":1}],"monitoringOptions":{"monitor":"all"}}` (what the app sent: the defect) | `monitored: false` | 3 of 3 |
| then `{"artist":[{"id":1,"monitored":true}],"monitoringOptions":{"monitor":"all"}}` | `monitored: true` | 3 of 3 |
| after None again, with `monitored: true`: existing / missing / latest / first / future / all | `true` each | 0 / 3 / 1 / 1 / 0 / 3 of 3 |
| `none` with `monitored: true` | `monitored: false` | 0 of 3 |
| `all` with `monitored: false` | `monitored: false` | 3 of 3 |
| `all` with `monitored: true` on an already monitored artist | `monitored: true` | 3 of 3 |
| `monitored: "yes"` | 400 problem details | not changed |
| an artist id that does not exist, `monitored: true` | 500 | not changed |

So `monitored: true` per artist in `artist[]` is accepted by both versions, every option but None leaves the
artist monitored with it, and None unmonitors the artist whatever else is sent. Owner decision: the app sends
`monitored: true` with every option but None (the monitor option of an artist in the edit sheet), and the
sheet says, under the chosen option and before Apply, that the option also monitors the artist when the artist
is unmonitored ([decision](../decisions/2026-12-13-lidarr-monitor-option-monitors-the-artist.md)). The app's
bulk monitoring of a selection follows the same rule from #648 ([record](lidarr-bulk-monitoring-monitors-the-artists-648.md#lidarr-bulk-monitoring-monitors-the-artists-648)).

Fixtures, in `packages/modules/lidarr/test/fixtures/2.0.7.3849` and `.../3.1.6.5079`, sanitised with
`tool/sanitize_fixture.dart` (closed allow-list): `artist_after_none.json`, `artist_after_none_then_all.json`
(the defect), `artist_after_monitoring_all.json` and `albumstudio_refused_monitored.json`.
`test/contract/monitor_artist_test.dart` replays them for both versions: after None and then All the artist
reads `monitored: true`.
