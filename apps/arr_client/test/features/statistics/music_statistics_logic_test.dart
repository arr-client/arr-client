library;

import 'dart:convert';
import 'dart:io';

import 'package:arr_client/features/statistics/music_statistics_logic.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'music_support.dart';

void main() {
  test('totals count artists, albums, tracks, size and what is missing', () {
    final stats = MusicStats.of(collection());

    expect(stats.artistCount, 4);
    expect(stats.monitoredArtists, 3);
    expect(stats.albumCount, 7);
    expect(stats.tracksOnDisk, 44);
    expect(stats.trackCount, 66);
    expect(stats.missingTracks, 22);
    expect(stats.sizeOnDisk, 9 * gib);
    expect(stats.percentOnDisk, 66);
    expect(stats.averageTrackSize, (9 * gib / 44).round());
  });

  test('more files than tracks never makes a negative gap', () {
    final stats = MusicStats.of([singer(1, files: 9, tracks: 4)]);

    expect(stats.missingTracks, 0);
  });

  test('an empty library has no division by zero', () {
    final stats = MusicStats.of(const []);

    expect(stats.artistCount, 0);
    expect(stats.percentOnDisk, 0);
    expect(stats.averageTrackSize, 0);
    expect(stats.biggest, isEmpty);
  });

  test(
    'groups artists by profile, type and tag, leaving out what is unset',
    () {
      final stats = MusicStats.of(collection());

      expect({for (final g in stats.byProfile) g.key: g.count}, {1: 2, 2: 1});
      expect(
        {for (final g in stats.byType) g.key: g.count},
        {'Person': 2, 'Group': 1},
      );
      expect({for (final g in stats.byTag) g.key: g.count}, {7: 1});
    },
  );

  test('lists the ten biggest artists, biggest first, with ties by name', () {
    final stats = MusicStats.of([
      for (var id = 1; id <= 12; id++) singer(id, size: id * gib, files: id),
      singer(13, size: 12 * gib),
      singer(14),
    ]);

    expect(stats.biggest, hasLength(artistSizeLimit));
    expect(stats.biggest.first.title, 'Artist 12');
    expect(stats.biggest[1].title, 'Artist 13');
    expect(stats.biggest.last.title, 'Artist 4');
  });

  test('counts the artists that are downloading', () {
    final stats = MusicStats.of([
      singer(1, state: ItemState.downloading),
      singer(2),
    ]);

    expect(stats.downloading, 1);
  });

  group('most missing', () {
    test('ranks monitored artists by missing tracks, ties by title', () {
      final stats = MusicStats.of([
        singer(1, tracks: 10, files: 4),
        singer(2, tracks: 9, files: 3),
        singer(3, tracks: 20, files: 4),
        singer(4, tracks: 6),
      ]);

      expect(
        [for (final row in stats.missingRanked) row.title],
        ['Artist 3', 'Artist 1', 'Artist 2', 'Artist 4'],
      );
      expect(
        [for (final row in stats.missingRanked) row.missing],
        [16, 6, 6, 6],
      );
      expect(stats.missingRanked.first.tracks, 20);
    });

    test('leaves out unmonitored artists and counts what they miss', () {
      final stats = MusicStats.of([
        singer(1, tracks: 10, files: 4),
        singer(2, tracks: 50, monitored: false),
      ]);

      expect(stats.missingRanked.map((row) => row.title), ['Artist 1']);
      expect(stats.unmonitoredMissing, 50);
    });

    test('leaves out artists with no gap, no tracks or more files', () {
      final stats = MusicStats.of([
        singer(1, tracks: 10, files: 10),
        singer(2),
        singer(3, tracks: 4, files: 9),
      ]);

      expect(stats.missingRanked, isEmpty);
      expect(stats.mostMissing, isEmpty);
      expect(stats.unmonitoredMissing, 0);
    });

    test('shows ten rows at most', () {
      final stats = MusicStats.of([
        for (var id = 1; id <= 13; id++) singer(id, tracks: id),
      ]);

      expect(stats.missingRanked, hasLength(13));
      expect(stats.mostMissing, hasLength(mostMissingLimit));
      expect(stats.mostMissing.first.missing, 13);
      expect(stats.mostMissing.last.missing, 4);
    });

    test('the gaps of every artist add up to the missing total', () {
      final stats = MusicStats.of([
        ...collection(),
        singer(5, tracks: 7, files: 2),
        singer(6, tracks: 9, files: 1, monitored: false),
        singer(7, tracks: 3, files: 8),
      ]);

      final listed = stats.missingRanked.fold(
        0,
        (sum, row) => sum + row.missing,
      );

      expect(stats.unmonitoredMissing, 8);
      expect(listed + stats.unmonitoredMissing, stats.missingTracks);
      expect(stats.missingTracks, 35);
    });

    for (final version in ['3.1.6.5079', '2.0.7.3849']) {
      test('adds up for the recorded artists of Lidarr $version', () {
        final raw = jsonDecode(
          File(
            '../../packages/modules/lidarr/test/fixtures/$version/'
            'artist.json',
          ).readAsStringSync(),
        ) as List<Object?>;
        final artists = [
          for (final (index, entry) in raw.indexed)
            () {
              final map = entry! as Map<String, Object?>;
              final statistics = map['statistics']! as Map<String, Object?>;
              return singer(
                index + 1,
                monitored: map['monitored']! as bool,
                files: statistics['trackFileCount']! as int,
                tracks: statistics['trackCount']! as int,
              );
            }(),
        ];
        final stats = MusicStats.of(artists);

        final listed = stats.missingRanked.fold(
          0,
          (sum, row) => sum + row.missing,
        );
        expect(listed + stats.unmonitoredMissing, stats.missingTracks);
        for (final row in stats.missingRanked) {
          final artist = artists.singleWhere((a) => a.ref == row.ref);
          expect(artist.monitored, isTrue);
          expect(row.missing, artist.trackCount - artist.trackFileCount);
        }
      });
    }
  });
}
