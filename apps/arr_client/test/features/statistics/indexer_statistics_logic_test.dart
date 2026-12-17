library;

import 'package:arr_client/features/calendar/today.dart' show addDays;
import 'package:arr_client/features/statistics/indexer_statistics_logic.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

IndexerStat _stat(
  int id, {
  int queries = 0,
  int grabs = 0,
  int failedQueries = 0,
  int failedGrabs = 0,
  int average = 0,
}) => IndexerStat(
  id: id,
  name: 'Indexer $id',
  queries: queries,
  grabs: grabs,
  failedQueries: failedQueries,
  failedGrabs: failedGrabs,
  averageResponseMs: average,
);

void main() {
  test(
    'the shared window is the one the statistics screen has always asked',
    () {
      for (final today in [DateTime(2026, 12, 16), DateTime(2027, 1, 1)]) {
        for (final period in StatisticsPeriod.values) {
          final window = indexerStatisticsWindow(today, period.days);
          expect(window.from, addDays(today, -period.days));
          expect(window.to, addDays(today, 1));
        }
      }
    },
  );

  test('a row is slow by the shared rule', () {
    expect(slowResponseMs, 2000);
    expect(IndexerRow(_stat(1, queries: 1, average: 2000)).slow, isTrue);
    expect(IndexerRow(_stat(1, queries: 1, average: 1999)).slow, isFalse);
  });

  test('leaves out an indexer that was not used', () {
    final summary = IndexerStatsSummary.of([_stat(1), _stat(2, queries: 1)]);

    expect(summary.rows.map((row) => row.id), [2]);
    expect(IndexerStatsSummary.of([_stat(1)]).isEmpty, isTrue);
  });

  test(
    'adds the totals, a failed query or grab being one of those counted',
    () {
      final summary = IndexerStatsSummary.of([
        _stat(1, queries: 20, grabs: 3, failedQueries: 5, average: 300),
        _stat(2, queries: 10, grabs: 1, failedGrabs: 1, average: 3000),
      ]);

      expect(summary.queries, 30);
      expect(summary.grabs, 4);
      expect(summary.failures, 6);
      expect(summary.tries, 34);
      expect(summary.failurePercent, 17);
      expect(summary.averageResponseMs, 1200);
    },
  );

  test('weighs the average response by the answered queries', () {
    final summary = IndexerStatsSummary.of([
      _stat(1, queries: 1, average: 100),
      _stat(2, queries: 3, average: 500),
    ]);

    expect(summary.averageResponseMs, 400);
  });

  test('has no average without an answered query', () {
    final summary = IndexerStatsSummary.of([
      _stat(1, grabs: 2, failedGrabs: 1),
    ]);

    expect(summary.averageResponseMs, 0);
    expect(summary.bySpeed(), isEmpty);
    expect(summary.slowest, isNull);
  });

  test('calls failing from one in ten, and slow from two seconds', () {
    final rows = IndexerStatsSummary.of([
      _stat(1, queries: 10, failedQueries: 1, average: 1999),
      _stat(2, queries: 100, failedQueries: 9, average: 2000),
      _stat(3, queries: 5, failedGrabs: 0),
    ]).rows;

    expect(rows[0].failurePercent, 10);
    expect(rows[0].failing, isTrue);
    expect(rows[0].slow, isFalse);
    expect(rows[1].failurePercent, 9);
    expect(rows[1].failing, isFalse);
    expect(rows[1].slow, isTrue);
    expect(rows[2].failing, isFalse);
  });

  test('never rounds a failure down to nothing or up to everything', () {
    final rows = IndexerStatsSummary.of([
      _stat(1, queries: 1000, failedQueries: 1),
      _stat(2, queries: 1, failedQueries: 1),
    ]).rows;

    expect(rows[0].failurePercent, 1);
    expect(rows[1].failurePercent, 100);
  });

  test('ranks by failure rate, then slowness, then queries, then name', () {
    final summary = IndexerStatsSummary.of([
      _stat(1, queries: 100, failedQueries: 10, average: 100),
      _stat(2, queries: 10, failedQueries: 5, average: 900),
      _stat(3, queries: 50, average: 5000),
      _stat(4, queries: 50, average: 5000),
    ]);

    expect(summary.byFailure().map((row) => row.id), [2, 1]);
    expect(summary.mostFailing!.id, 2);
    expect(summary.bySpeed().map((row) => row.id), [3, 4, 2, 1]);
    expect(summary.slowest!.id, 3);
    expect(summary.byQueries().map((row) => row.id), [1, 3, 4, 2]);
  });

  test('names the indexer that was grabbed from most', () {
    expect(IndexerStatsSummary.of([_stat(1, queries: 1)]).mostGrabbed, isNull);
    final summary = IndexerStatsSummary.of([
      _stat(1, queries: 1, grabs: 2),
      _stat(2, queries: 1, grabs: 5),
    ]);

    expect(summary.mostGrabbed!.id, 2);
  });

  group('the apps that asked', () {
    IndexerAppStat app(String? name, int queries, [int grabs = 0]) =>
        IndexerAppStat(app: name, queries: queries, grabs: grabs);

    List<(String?, int, int)> shown(List<IndexerAppStat> stats) => [
      for (final row in appRows(stats)) (row.name, row.queries, row.grabs),
    ];

    test('are ordered by queries, then grabs, then name', () {
      expect(
        shown([
          app('Radarr', 5),
          app('Sonarr', 9),
          app('Lidarr', 5, 2),
          app('Bookworm', 5),
        ]),
        [
          ('Sonarr', 9, 0),
          ('Lidarr', 5, 2),
          ('Bookworm', 5, 0),
          ('Radarr', 5, 0),
        ],
      );
    });

    test('add up the versions of one app, whatever the case', () {
      expect(
        shown([app('Sonarr', 4, 1), app('sonarr', 6), app('SONARR', 1, 1)]),
        [('sonarr', 11, 2)],
      );
    });

    test('name a group by its biggest entry, the same in any order', () {
      final stats = [app('sonarr', 2), app('Sonarr', 2), app('SONARR', 1)];
      expect(shown(stats), shown(stats.reversed.toList()));
      expect(shown(stats).single.$1, 'Sonarr');
    });

    test('leave out an app with no query and no grab', () {
      expect(shown([app('Idle', 0), app('Busy', 0, 1)]), [('Busy', 0, 1)]);
      expect(shown([]), isEmpty);
    });

    test('keep an unnamed app, last among equals, once', () {
      expect(shown([app(null, 3), app('', 2), app('Zed', 5)]), [
        ('Zed', 5, 0),
        (null, 5, 0),
      ]);
    });

    test('tie-break deterministically for more than ten apps', () {
      final stats = [for (var i = 0; i < 12; i++) app('App ${i % 4}', 3)];
      final rows = appRows(stats);
      expect(rows.map((row) => row.name), ['App 0', 'App 1', 'App 2', 'App 3']);
      expect(rows.map((row) => row.queries), [9, 9, 9, 9]);
    });
  });

  test('offers the periods of seven, thirty and ninety days', () {
    expect(StatisticsPeriod.values.map((period) => period.days), [7, 30, 90]);
  });
}
