library;

import 'package:arr_client/features/home/dashboard/dashboard_logic.dart'
    show percentOf;
import 'package:arr_client/features/statistics/statistics_logic.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  group('percentOf', () {
    final cases = <(int, int, int)>[
      (0, 0, 0),
      (5, 0, 0),
      (0, 10, 0),
      (-1, 10, 0),
      (1, 1000, 1),
      (1, 200, 1),
      (5, 1000, 1),
      (10, 1000, 1),
      (995, 1000, 99),
      (999, 1000, 99),
      (1000, 1000, 100),
      (1001, 1000, 100),
      (1, 3, 33),
      (2, 3, 66),
      (1, 2, 50),
      (199, 200, 99),
    ];
    for (final (part, whole, expected) in cases) {
      test('$part of $whole is $expected', () {
        expect(percentOf(part, whole), expected);
      });
    }
  });

  group('percent shown with something missing', () {
    test('995 files of 1000 is not 100%', () {
      final stats = LibraryStats.of([
        show(
          1,
          files: 995,
          seasons: const [
            Season(
              number: 1,
              monitored: true,
              episodeCount: 1000,
              episodeFileCount: 995,
              totalEpisodeCount: 1000,
            ),
          ],
        ),
      ]);

      expect(stats.missing, 5);
      expect(stats.percentOfAll, 99);
      expect(stats.percentComplete, 99);
    });

    test('a week with one of 300 missing is 99%', () {
      final stats = ActivityStats.of(
        range: ActivityRange.month,
        now: DateTime(2026, 11, 26, 12),
        events: [
          for (var i = 0; i < 300; i++)
            aired(DateTime(2026, 11, 25, 10), id: i, hasFile: i != 0),
        ],
      );

      expect(stats.percentDownloaded, 99);
    });

    test('one downloaded of 300 is 1%, and all of them is 100%', () {
      final now = DateTime(2026, 11, 26, 12);
      final one = ActivityStats.of(
        range: ActivityRange.month,
        now: now,
        events: [
          for (var i = 0; i < 300; i++)
            aired(DateTime(2026, 11, 25, 10), id: i, hasFile: i == 0),
        ],
      );
      final all = ActivityStats.of(
        range: ActivityRange.month,
        now: now,
        events: [aired(DateTime(2026, 11, 25, 10), hasFile: true)],
      );

      expect(one.percentDownloaded, 1);
      expect(all.percentDownloaded, 100);
    });
  });

  group('other group', () {
    test('keeps the top eight networks and sums the rest as Other', () {
      final stats = LibraryStats.of([
        for (var i = 0; i < 10; i++)
          show(i, network: 'N$i', size: 10 + i, files: 1),
        show(20, network: 'N0', size: 100, files: 2),
      ]);

      expect(stats.byNetwork, hasLength(9));
      expect(stats.byNetwork.first.key, 'N0');
      final other = stats.byNetwork.last;
      expect(other.key, otherGroup);
      expect(other.count, 2);
      expect(other.size, 12 + 11);
    });

    test('has no Other when everything is shown', () {
      final stats = LibraryStats.of([
        for (var i = 0; i < 8; i++) show(i, network: 'N$i'),
      ]);

      expect(stats.byNetwork, hasLength(8));
      expect(stats.byNetwork.any((g) => g.key == otherGroup), isFalse);
    });
  });

  group('library', () {
    test('an empty library is all zeros', () {
      final stats = LibraryStats.of(const []);

      expect(stats.seriesCount, 0);
      expect(stats.percentOfAll, 0);
      expect(stats.percentComplete, 0);
      expect(stats.averageEpisodeSize, 0);
      expect(stats.byProfile, isEmpty);
    });

    test('counts episodes as Sonarr does and leaves out the specials', () {
      final stats = LibraryStats.of([
        show(
          1,
          seasons: const [
            Season(number: 0, monitored: false, totalEpisodeCount: 2),
            Season(
              number: 1,
              monitored: true,
              episodeCount: 10,
              episodeFileCount: 10,
              totalEpisodeCount: 10,
            ),
            Season(
              number: 2,
              monitored: true,
              episodeCount: 8,
              episodeFileCount: 3,
              totalEpisodeCount: 12,
            ),
          ],
          size: 1700,
        ),
      ]);

      expect(stats.seasonCount, 2);
      expect(stats.completeSeasons, 1);
      expect(stats.totalEpisodes, 24);
      expect(stats.monitoredEpisodes, 18);
      expect(stats.episodeFiles, 13);
      expect(stats.missing, 5);
      expect(stats.notWanted, 6);
      expect(stats.completeSeries, 0);
      expect(stats.percentOfAll, 54);
      expect(stats.percentComplete, 72);
      expect(stats.averageEpisodeSize, 131);
    });

    test('never counts a negative number of missing episodes', () {
      final stats = LibraryStats.of([
        show(
          1,
          files: 12,
          seasons: const [
            Season(
              number: 1,
              monitored: true,
              episodeCount: 10,
              episodeFileCount: 12,
              totalEpisodeCount: 10,
            ),
          ],
        ),
      ]);

      expect(stats.missing, 0);
      expect(stats.notWanted, 0);
      expect(stats.completeSeries, 1);
    });

    test('groups by profile, tag, network and genre, biggest first', () {
      final stats = LibraryStats.of([
        show(1, profile: 1, tags: {7, 8}, size: 10, files: 1),
        show(2, profile: 2, tags: {7}, network: 'AMC', size: 30, files: 3),
        show(3, profile: 2, network: ' ', genres: const ['Drama', 'Crime']),
        show(4, profile: null, network: null, genres: const []),
      ]);

      expect(
        [for (final g in stats.byProfile) (g.key, g.count, g.size, g.files)],
        [(2, 2, 30, 3), (1, 1, 10, 1)],
      );
      expect([for (final g in stats.byTag) (g.key, g.count)], [(7, 2), (8, 1)]);
      expect(
        [for (final g in stats.byNetwork) (g.key, g.count)],
        [('AMC', 1), ('HBO', 1)],
      );
      expect(
        [for (final g in stats.byGenre) (g.key, g.count)],
        [('Drama', 3), ('Crime', 1)],
      );
    });

    test('counts series by status and type', () {
      final stats = LibraryStats.of([
        show(1),
        show(2, status: SeriesStatus.ended, type: SeriesType.daily),
        show(3, status: SeriesStatus.ended),
      ]);

      expect(stats.byStatus, {
        SeriesStatus.continuing: 1,
        SeriesStatus.ended: 2,
      });
      expect(stats.byType, {SeriesType.standard: 2, SeriesType.daily: 1});
    });
  });

  group('activity', () {
    final now = DateTime(2026, 11, 26, 12);

    test('splits a month into 30 days ending today', () {
      final stats = ActivityStats.of(range: ActivityRange.month, now: now);

      expect(stats.buckets, hasLength(30));
      expect(stats.buckets.first.start, DateTime(2026, 10, 28));
      expect(stats.buckets.last.start, DateTime(2026, 11, 26));
    });

    test('splits 90 days into 13 weeks, the oldest one short', () {
      final stats = ActivityStats.of(range: ActivityRange.quarter, now: now);

      expect(stats.buckets, hasLength(13));
      expect(stats.buckets.last.start, DateTime(2026, 11, 20));
      expect(stats.buckets.last.days, 7);
      expect(stats.buckets.first.days, 6);
      expect(stats.buckets.first.start, DateTime(2026, 8, 29));
      expect(stats.buckets.fold(0, (sum, b) => sum + b.days), 90);
    });

    test('puts episodes in the day they aired by the status the week uses', () {
      final stats = ActivityStats.of(
        range: ActivityRange.week,
        now: now,
        events: [
          aired(DateTime(2026, 11, 25, 20), hasFile: true),
          aired(DateTime(2026, 11, 25, 21), id: 2),
          aired(DateTime(2026, 11, 26, 20), id: 3),
          aired(DateTime(2026, 11, 19, 20), id: 4),
        ],
      );

      final yesterday = stats.buckets[5];
      expect(
        (yesterday.aired, yesterday.downloaded, yesterday.missing),
        (2, 1, 1),
      );
      expect(stats.buckets.last.aired, 0);
      expect(stats.aired, 2);
      expect(stats.percentDownloaded, 50);
    });

    test('adds the sizes of imports, and says when none had one', () {
      final sized = ActivityStats.of(
        range: ActivityRange.week,
        now: now,
        history: [
          imported(DateTime(2026, 11, 25, 22), size: '100'),
          imported(DateTime(2026, 11, 25, 23), id: 2, size: '50'),
          imported(DateTime(2026, 11, 26, 8), id: 3),
          imported(DateTime(2026, 11, 1, 8), id: 4, size: '9'),
        ],
      );
      final unsized = ActivityStats.of(
        range: ActivityRange.week,
        now: now,
        history: [imported(DateTime(2026, 11, 25, 22), size: '0')],
      );

      expect(sized.buckets[5].bytes, 150);
      expect(sized.buckets[5].imports, 2);
      expect(sized.buckets.last.imports, 1);
      expect(sized.imports, 3);
      expect(sized.bytes, 150);
      expect(sized.sized, isTrue);
      expect(unsized.imports, 1);
      expect(unsized.sized, isFalse);
    });

    test('counts only imports, not grabs', () {
      final stats = ActivityStats.of(
        range: ActivityRange.week,
        now: now,
        history: [
          HistoryEvent(
            id: 1,
            eventType: HistoryEventType.grabbed,
            date: DateTime(2026, 11, 25).toUtc(),
            sourceTitle: 'x',
            details: const {'size': '10'},
          ),
        ],
      );

      expect(stats.imports, 0);
      expect(stats.bytes, 0);
    });
  });
}
