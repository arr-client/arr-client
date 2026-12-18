import 'package:bazarr/src/api/bazarr_api.dart';
import 'package:bazarr/src/models/history_stats.dart';
import 'package:bazarr/src/screens/bazarr_source.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

class _Silent implements Logger {
  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {}
}

BazarrSource _source(Harness harness) => BazarrSource(
  instanceId: instanceId,
  provider: harness.subtitles,
  api: BazarrApi(harness.context.http),
  logger: _Silent(),
  cache: harness.cache,
);

int _sum(String name, String key, String version) =>
    (fixture(name, version)[key]! as List<Object?>)
        .cast<Map<String, Object?>>()
        .fold(0, (sum, day) => sum + (day['count']! as int));

Map<String, Object?> _day(Object? date, Object? count) => {
  'date': date,
  'count': count,
};

void main() {
  for (final version in versions) {
    group('Bazarr $version', () {
      test('reads the recorded week and month as sums of days', () async {
        final harness = Harness(version);

        final stats = await succeed(_source(harness).historyStats());

        expect(
          stats.week.movies,
          _sum('history_stats_week', 'movies', version),
        );
        expect(
          stats.week.episodes,
          _sum('history_stats_week', 'series', version),
        );
        expect(
          stats.month.movies,
          _sum('history_stats_month', 'movies', version),
        );
        expect(
          stats.month.episodes,
          _sum('history_stats_month', 'series', version),
        );
        expect((stats.week.movies, stats.week.episodes), (4, 3));
        expect((stats.month.movies, stats.month.episodes), (7, 7));
        expect(harness.server.sent, ['GET history/stats', 'GET history/stats']);
        expect(
          [for (final r in harness.server.requests) queryOf(r)],
          [
            {'timeFrame': 'week'},
            {'timeFrame': 'month'},
          ],
        );
      });
    });
  }

  test('a failed week read is the failure and the month is not read', () async {
    final harness = Harness();
    harness.server.routes['GET history/stats?week'] = failedAnswer(
      const Unreachable(),
    );

    final answer = await _source(harness).historyStats();

    expect((answer as Err).error, isA<Unreachable>());
    expect(harness.server.sent, ['GET history/stats']);
  });

  test('a failed month read is the failure', () async {
    final harness = Harness();
    harness.server.routes['GET history/stats?month'] = failedAnswer(
      const Unreachable(),
    );

    final answer = await _source(harness).historyStats();

    expect((answer as Err).error, isA<Unreachable>());
    expect(harness.server.sent, hasLength(2));
  });

  test('an answer that is not statistics is malformed', () async {
    final harness = Harness();
    harness.server.routes['GET history/stats?week'] = jsonAnswer([1, 2]);

    final answer = await _source(harness).historyStats();

    expect((answer as Err).error, isA<MalformedResponse>());
  });

  test('skips a malformed day and a count it cannot trust, and adds repeated dates', () {
    final counts = readDownloadCounts({
      'movies': [
        _day('2026-12-01', 2),
        _day('2026-12-02', -5),
        _day('2026-12-03', 1000001),
        _day('2026-12-04', '3'),
        _day('2026-12-05', 1.5),
        _day('yesterday', 4),
        _day(null, 4),
        'junk',
        _day('2026-12-06', 3),
      ],
      'series': [_day('2026-12-01', 1), _day('2026-12-01', 9)],
    });

    expect(counts.movies, 5);
    expect(counts.episodes, 10);
  });

  test('reads at most 400 days', () {
    final counts = readDownloadCounts({
      'movies': [
        for (var day = 0; day < 500; day++) _day('${1000 + day}-01-01', 1),
      ],
      'series': <Object?>[],
    });

    expect(counts.movies, 400);
    expect(counts.episodes, 0);
  });

  for (final version in versions) {
    test('the recorded days of $version add up to the totals', () {
      for (final name in ['history_stats_week', 'history_stats_month']) {
        final counts = readDownloadCounts(fixture(name, version));

        expect(
          counts.days.fold(0, (sum, day) => sum + (day.movies ?? 0)),
          counts.movies,
        );
        expect(
          counts.days.fold(0, (sum, day) => sum + (day.episodes ?? 0)),
          counts.episodes,
        );
        expect(counts.days.every((day) => day.movies != null), isTrue);
        expect(
          counts.days.map((day) => day.date),
          orderedEquals([...counts.days.map((day) => day.date)]..sort()),
        );
      }
    });
  }

  test('the recorded week has a day with episodes and zero days', () {
    final counts = readDownloadCounts(fixture('history_stats_week'));

    expect(counts.days, hasLength(HistoryStatsFrame.week.days));
    expect(counts.busiest?.total, greaterThan(0));
    expect(counts.days.any((day) => day.total == 0), isTrue);
  });

  test('a date with one list only is a gap, never a zero', () {
    final counts = readDownloadCounts({
      'movies': [_day('2026-12-01', 2), _day('2026-12-02', 0)],
      'series': [_day('2026-12-02', 3), _day('2026-12-03', 1)],
    });

    expect(
      [for (final day in counts.days) (day.date, day.movies, day.episodes)],
      [('2026-12-01', 2, null), ('2026-12-02', 0, 3), ('2026-12-03', null, 1)],
    );
    expect(counts.movies, 2);
    expect(counts.episodes, 4);
  });

  test('a malformed day is left out and the rest are kept in date order', () {
    final counts = readDownloadCounts({
      'movies': [
        _day('2026-12-03', 1),
        _day('nope', 4),
        _day('2026-12-02', -1),
        _day('2026-12-01', 2),
      ],
      'series': <Object?>[],
    });

    expect(counts.days.map((day) => day.date), ['2026-12-01', '2026-12-03']);
    expect(counts.movies, 3);
  });

  test('the busiest day is the first of the largest', () {
    final counts = readDownloadCounts({
      'movies': [_day('2026-12-01', 1), _day('2026-12-02', 3)],
      'series': [_day('2026-12-01', 2), _day('2026-12-02', 0)],
    });

    expect(counts.busiest?.date, '2026-12-01');
    expect(
      readDownloadCounts({
        'movies': [_day('2026-12-01', 0)],
        'series': <Object?>[],
      }).busiest,
      isNull,
    );
  });

  test('an answer without the lists is malformed', () {
    expect(
      () => readDownloadCounts({'movies': <Object?>[]}),
      throwsFormatException,
    );
    expect(
      () => readDownloadCounts({'movies': 3, 'series': <Object?>[]}),
      throwsFormatException,
    );
  });
}
