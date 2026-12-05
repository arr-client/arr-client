import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

final _batch = [for (var n = 1; n <= 26; n++) n];

const _none = (null, <int>[], <int>[], false);

final _cases = [
  (
    '4.0.0.748',
    [
      (null, <int>[], [2], false),
      (null, <int>[], [1, 2, 3], false),
      (null, <int>[], _batch, false),
      (null, <int>[], _batch, false),
      _none,
      _none,
    ],
  ),
  (
    '4.0.20.3014',
    [
      (null, <int>[], [2], false),
      (null, <int>[], [1, 2, 3], false),
      (null, <int>[], _batch, false),
      _none,
      (1, [5], [105], false),
      _none,
    ],
  ),
  (
    '5.0.0.3041',
    [
      (null, <int>[], [2], false),
      (null, <int>[], [1, 2, 3], false),
      (null, <int>[], _batch, false),
      _none,
      _none,
      _none,
      _none,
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
