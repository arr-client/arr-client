// What a release is numbered by (issue 219). Sonarr sends season 0 for a
// release it parsed to no season, as one named by its absolute numbers only,
// and also for Specials; the records are those of each version's release
// recording with the parse fields of the releases the real servers parsed from
// `[Group] Cowboy Bebop - 02 [720p]` and its like.

import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

/// The version, its recording of numbered releases, and what each of them
/// parsed to: season, episodes, absolute numbers and whether it is a pack.
final _cases = [
  (
    '4.0.0.748',
    'releases_numbering',
    [
      (null, <int>[], [2], false),
      (null, <int>[], [1, 2, 3], false),
      // This version parses a pack of an anime to season 0 and no flag.
      (null, <int>[], [for (var n = 1; n <= 26; n++) n], false),
    ],
  ),
  (
    '4.0.20.3014',
    'manage_releases_numbering',
    [
      (null, <int>[], [2], false),
      (null, <int>[], [1, 2, 3], false),
      // A full season without absolute numbers has no numbering.
      (null, <int>[], <int>[], false),
      (1, [5], [105], false),
    ],
  ),
  (
    '5.0.0.3041',
    'releases_numbering',
    [
      (null, <int>[], [2], false),
      (null, <int>[], [1, 2, 3], false),
      (null, <int>[], <int>[], false),
      (null, <int>[], <int>[], false),
    ],
  ),
];

void main() {
  for (final (version, name, expected) in _cases) {
    test('Sonarr $version reads the numbering of its releases', () async {
      final server = FakeSonarr();
      final body = File('test/fixtures/$version/$name.json').readAsStringSync();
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
