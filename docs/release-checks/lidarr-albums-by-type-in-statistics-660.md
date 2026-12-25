## Lidarr: albums by type in Statistics (#660)

The change is in v0.9.0-beta.1. Recorded on 2026-12-15 (UTC) for
[#660](https://github.com/arr-client/arr-client/issues/660), over plain HTTP (`X-Api-Key`, no app code) against two
throwaway containers: Lidarr **2.0.7.3849** (`lscr.io/linuxserver/lidarr:2.0.7.3849-ls153`) and **3.1.6.5079**
(`3.1.6.5079-ls50`), each with one artist added from Lidarr's own metadata service (30 albums; metadata profile
limited to Album, EP and Single, official releases; monitor none). The containers and their volumes were removed
afterwards. Not run: any other version, an artist with files, a library of thousands of albums, and the app on a screen
against these servers.

`GET /api/v1/album` with no parameter answers every album of the library in one request on both versions, an empty
list on an empty library, each album with `albumType`. 30 albums were 291 KB sanitised (about 10 KB each, the releases
are embedded), so a library of several thousand albums is tens of MB (a synthetic body of 6,000 albums, compact, is 35 MB; unmeasured on a real library); the app refuses an answer over 64 MiB and says so
on that card only. Counts on both versions: Single 16, EP 12, Album 2.

Fixtures, in `packages/modules/lidarr/test/fixtures/2.0.7.3849` and `.../3.1.6.5079`, sanitised with
`tool/sanitize_fixture.dart` (closed allow-list): `album_library.json`. `test/contract/album_types_test.dart` and
`versions_test.dart` replay them. [Decision](../decisions/2026-12-15-lidarr-statistics-albums-by-type.md).
