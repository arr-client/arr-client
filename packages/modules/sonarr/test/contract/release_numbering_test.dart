// What a release is numbered by (issue 219). Sonarr sends season 0 for a
// release it parsed to no season, as one named by its absolute numbers only,
// and also for Specials. `release_push_anime.json` of each version holds the
// answers of `POST release/push` for a series of type anime, one per release
// name (`[Group] Cowboy Bebop - 02 [720p]`, `- 01-03`, `(01-26) Batch`,
// `S01 (01-26)`, `- 105 - S01E05`, `Cowboy.Bebop.S00E01...`, and on 5.0
// `- Special 2`; 4.0 could not parse that one), joined into one list and
// sanitized by tool/sanitize_fixture.dart. The records are what the servers
// sent, the resource of `GET release`.

import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

/// The 26 numbers of a batch of a whole anime.
final _batch = [for (var n = 1; n <= 26; n++) n];

/// No numbering: a release without absolute numbers has none.
const _none = (null, <int>[], <int>[], false);

/// The version, and what each recorded release parsed to, in the order they
/// were pushed: season, episodes, absolute numbers and whether it is a pack.
final _cases = [
  (
    '4.0.0.748',
    [
      (null, <int>[], [2], false),
      (null, <int>[], [1, 2, 3], false),
      (null, <int>[], _batch, false),
      // `S01 (01-26)`: this version parsed it to season 0 as well.
      (null, <int>[], _batch, false),
      _none, // `105 - S01E05`
      _none, // `S00E01`
    ],
  ),
  (
    '4.0.20.3014',
    [
      (null, <int>[], [2], false),
      (null, <int>[], [1, 2, 3], false),
      (null, <int>[], _batch, false),
      _none, // `S01 (01-26)`: a full season of season 1, no absolute numbers
      (1, [5], [105], false),
      _none, // `S00E01`
    ],
  ),
  (
    '5.0.0.3041',
    [
      (null, <int>[], [2], false),
      (null, <int>[], [1, 2, 3], false),
      (null, <int>[], _batch, false),
      _none, // `S01 (01-26)`
      _none, // `105 - S01E05`: no absolute number here
      _none, // `S00E01`
      _none, // `Special 2`: season 0, special, no episodes or absolute numbers
    ],
  ),
];

void main() {
  for (final (version, expected) in _cases) {
    test('Sonarr $version reads the numbering of its releases', () async {
      final server = FakeSonarr();
      final body = File('test/fixtures/$version/release_push_anime.json')
          .readAsStringSync();
      expect(jsonDecode(body), hasLength(expected.length));
      server.overrides['release'] = FakeSonarr.body(body);
      final harness = Harness(server: server);

      final releases = await ok(
        harness.releases.releases(
          MediaTarget(
            ItemRef(
              instanceId: instanceId,
              kind: MediaKind.episode,
              remoteId: 1,
            ),
          ),
        ),
      );

      String describe((int?, List<int>, List<int>, bool) numbering) =>
          '${numbering.$1} ${numbering.$2} ${numbering.$3} ${numbering.$4}';
      expect(
        [
          for (final release in releases)
            describe((
              release.numbering?.seasonNumber,
              release.numbering?.episodeNumbers ?? <int>[],
              release.numbering?.absoluteEpisodeNumbers ?? <int>[],
              release.numbering?.fullSeason ?? false,
            )),
        ],
        [for (final numbering in expected) describe(numbering)],
      );
    });
  }
}
