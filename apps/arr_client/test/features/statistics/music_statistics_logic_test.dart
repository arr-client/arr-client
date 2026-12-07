library;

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
}
