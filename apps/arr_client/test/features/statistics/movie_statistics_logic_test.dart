library;

import 'package:arr_client/features/statistics/movie_statistics_logic.dart';
import 'package:arr_client/features/statistics/statistics_logic.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'movie_support.dart';

Map<Object, int> _counts(List<StatGroup> groups) => {
  for (final group in groups) group.key: group.count,
};

void main() {
  group('the totals', () {
    final stats = MovieStats.of(shelf());

    test('count the movies and say which are watched for', () {
      expect(stats.movieCount, 7);
      expect(stats.monitoredMovies, 6);
    });

    test('split every movie into exactly one state', () {
      expect(stats.onDisk, 3);
      expect(stats.missing, 2);
      expect(stats.notReleased, 1);
      expect(stats.unmonitored, 1);
      expect(
        stats.onDisk + stats.missing + stats.notReleased + stats.unmonitored,
        stats.movieCount,
      );
    });

    test('sum the size and give the average file', () {
      expect(stats.sizeOnDisk, 14 * gib);
      expect(stats.averageFileSize, (14 * gib / 3).round());
    });

    test('say how much of what is wanted and out is on disk', () {
      expect(stats.percentComplete, 60);
      expect(stats.percentOnDisk, 42);
    });
  });

  group('a movie with a download behind it', () {
    final stats = MovieStats.of([
      film(1, quality: 'SDTV', size: gib),
      film(2, queue: QueueEffect.downloading),
      film(3, queue: QueueEffect.downloading, available: false),
      film(4, queue: QueueEffect.needsAttention),
      film(5),
      film(6, available: false),
      film(7, monitored: false),
    ]);

    test('is counted by the state the library shows, not as missing', () {
      expect(stats.downloading, 2);
      expect(stats.needsAttention, 1);
      expect(stats.missing, 1);
      expect(stats.notReleased, 1);
      expect(stats.unmonitored, 1);
      expect(stats.onDisk, 1);
    });

    test('still adds up to the library', () {
      expect(
        stats.onDisk +
            stats.downloading +
            stats.needsAttention +
            stats.missing +
            stats.notReleased +
            stats.unmonitored,
        stats.movieCount,
      );
    });

    test('is wanted, so it counts against how complete the library is', () {
      expect(stats.percentComplete, 20);
    });
  });

  group('a monitored movie that is not out yet', () {
    test('is not missing, and a missing one is', () {
      final stats = MovieStats.of([
        film(1, available: false),
        film(2, available: null),
        film(3, available: true),
      ]);

      expect(stats.notReleased, 1);
      expect(stats.missing, 2);
    });

    test('an unmonitored movie with a file is on disk, not unmonitored', () {
      final stats = MovieStats.of([
        film(1, monitored: false, quality: 'SDTV', size: gib),
        film(2, monitored: false),
      ]);

      expect(stats.onDisk, 1);
      expect(stats.unmonitored, 1);
      expect(stats.missing, 0);
    });
  });

  group('the shape of the library', () {
    final stats = MovieStats.of(shelf());

    test('names the quality profiles with counts and size', () {
      expect(_counts(stats.byProfile), {1: 5, 2: 1});
      expect(stats.byProfile.first.size, 14 * gib - 4 * gib);
    });

    test('lists the tags', () {
      expect(_counts(stats.byTag), {7: 1});
    });

    test('puts file quality by the files that have one', () {
      expect(_counts(stats.byQuality), {'Bluray-1080p': 2, 'WEBDL-720p': 1});
      expect(stats.byQuality.first.size, 12 * gib);
    });

    test('counts genres once per movie, and none for a movie without', () {
      expect(_counts(stats.byGenre), {'Drama': 6, 'Crime': 1});
    });

    test('counts studios and skips a movie without one', () {
      expect(_counts(stats.byStudio), {'A24': 5, 'Pixar': 1});
    });

    test('counts decades oldest first and skips a movie without a year', () {
      expect(stats.byDecade.map((g) => g.key), [1990, 2000, 2010, 2020]);
      expect(stats.byDecade.map((g) => g.count), [2, 2, 1, 1]);
      expect(stats.byDecade.first.size, 12 * gib);
    });

    test('keeps decades in time order, not in order of size', () {
      final stats = MovieStats.of([
        film(1, year: 2021),
        film(2, year: 2022),
        film(3, year: 2023),
        film(4, year: 1985),
        film(5, year: 1955),
        film(6, year: 1955),
      ]);

      expect(stats.byDecade.map((g) => g.key), [1950, 1980, 2020]);
      expect(stats.byDecade.map((g) => g.count), [2, 1, 3]);
    });

    test('counts the status the server gives', () {
      expect(stats.byStatus, {
        MovieStatus.released: 6,
        MovieStatus.announced: 1,
      });
    });
  });

  group('a long tail', () {
    test('keeps the biggest genres and one group for the rest', () {
      final stats = MovieStats.of([
        for (var i = 0; i < 12; i++)
          film(i, genres: ['G$i'], year: 1990 + i * 3),
      ]);

      expect(stats.byGenre, hasLength(topGroupLimit + 1));
      expect(stats.byGenre.last.key, same(otherGroup));
      expect(stats.byGenre.last.count, 4);
      expect(stats.byDecade, hasLength(4));
    });
  });

  group('an empty library', () {
    test('is zero everywhere and divides by nothing', () {
      final stats = MovieStats.of(const []);

      expect(stats.movieCount, 0);
      expect(stats.averageFileSize, 0);
      expect(stats.percentComplete, 0);
      expect(stats.percentOnDisk, 0);
      expect(stats.byProfile, isEmpty);
      expect(stats.byDecade, isEmpty);
      expect(stats.byStatus, isEmpty);
    });
  });
}
