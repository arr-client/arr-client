## Lidarr: bulk monitoring monitors the artists (#648)

The change is in v0.9.0-beta.1. Recorded on 2026-12-14 (UTC) for
[#648](https://github.com/arr-client/arr-client/issues/648), over plain HTTP (`X-Api-Key`, no app code)
against two throwaway containers: Lidarr **2.0.7.3849** (`lscr.io/linuxserver/lidarr:2.0.7.3849-ls153`) and
**3.1.6.5079** (`3.1.6.5079-ls50`), each with three artists added from Lidarr's own metadata service
(Portishead, Massive Attack, Tricky; 3, 5 and 14 albums; monitor All). The containers, config folders and
the 2.0.7 image were removed afterwards. Not run: any other version, an artist with files, and the app on a
screen against these servers.

Artist 1 stayed monitored; artists 2 and 3 were set to None (so unmonitored). Then one request for all three
(`POST /api/v1/albumstudio`, answer 202 `{}`), identical on both versions:

| Request body, artists 1, 2, 3 | Artists read (monitored) | Albums monitored (1, 2, 3) |
|---|---|---|
| `monitored` absent, option `all` (what the app sent: the defect) | true, false, false | 3, 5, 14 of 3, 5, 14 |
| `monitored: true` on each, option `all` | true, true, true | 3, 5, 14 |
| `monitored: true` on each, after None for 2 and 3: existing / missing / latest / first / future | true, true, true | 0 / all / 1 / 1 / 0 for each artist |
| `monitored: true` on each, option `none` | false, false, false | 0 |
| `monitored: true` on each, option `all`, after that None (all three unmonitored) | true, true, true | 3, 5, 14 |

So an artist that was already monitored is not harmed, and every selected artist reads monitored after any option
but None. Owner decision: bulk monitoring follows the rule of the artist's edit sheet
([decision](../decisions/2026-12-14-lidarr-bulk-monitoring-monitors-the-artists.md)).

Fixtures, in `packages/modules/lidarr/test/fixtures/2.0.7.3849` and `.../3.1.6.5079`, sanitised with
`tool/sanitize_fixture.dart` (closed allow-list): `artist_monitored_before_bulk.json`,
`artist_unmonitored_before_bulk.json`, `artist_monitored_after_bulk.json` and
`artist_unmonitored_after_bulk.json`. `test/contract/monitor_bulk_test.dart` replays them for both versions.
