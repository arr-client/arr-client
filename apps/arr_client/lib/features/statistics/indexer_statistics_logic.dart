library;

import 'package:core/core.dart';

import '../home/dashboard/dashboard_logic.dart' show percentOf;

enum StatisticsPeriod {
  week(7),
  month(30),
  quarter(90);

  const StatisticsPeriod(this.days);

  final int days;
}

const failingPercent = 10;

const indexerChartLimit = 10;

final class IndexerRow {
  const IndexerRow(this.stat);

  final IndexerStat stat;

  int get id => stat.id;
  String get name => stat.name;

  int get attempts => stat.queries;

  int get tries => stat.queries + stat.grabs;

  int get failures => stat.failures;

  int get failurePercent => percentOf(failures, tries);

  bool get failing => failures > 0 && failurePercent >= failingPercent;

  bool get slow => stat.slow;
}

final class IndexerStatsSummary {
  IndexerStatsSummary._(this.rows);

  factory IndexerStatsSummary.of(List<IndexerStat> stats) {
    final rows = [
      for (final stat in stats)
        if (IndexerRow(stat).tries > 0) IndexerRow(stat),
    ];
    return IndexerStatsSummary._(rows);
  }

  final List<IndexerRow> rows;

  bool get isEmpty => rows.isEmpty;

  int get queries => rows.fold(0, (sum, row) => sum + row.attempts);

  int get grabs => rows.fold(0, (sum, row) => sum + row.stat.grabs);

  int get failures => rows.fold(0, (sum, row) => sum + row.failures);

  int get tries => rows.fold(0, (sum, row) => sum + row.tries);

  int get failurePercent => percentOf(failures, tries);

  int get averageResponseMs {
    final answered = rows.fold(0, (sum, row) => sum + row.stat.queries);
    if (answered == 0) return 0;
    final total = rows.fold(
      0,
      (sum, row) => sum + row.stat.averageResponseMs * row.stat.queries,
    );
    return (total / answered).round();
  }

  List<IndexerRow> byQueries() => _sorted(
    rows,
    (a, b) => b.attempts != a.attempts
        ? b.attempts.compareTo(a.attempts)
        : b.stat.grabs.compareTo(a.stat.grabs),
  );

  List<IndexerRow> byFailure() => _sorted(
    [
      for (final row in rows)
        if (row.failures > 0) row,
    ],
    (a, b) {
      final rate = (b.failures * 1000 ~/ b.tries).compareTo(
        a.failures * 1000 ~/ a.tries,
      );
      return rate != 0 ? rate : b.failures.compareTo(a.failures);
    },
  );

  List<IndexerRow> bySpeed() => _sorted([
    for (final row in rows)
      if (row.stat.queries > 0) row,
  ], (a, b) => b.stat.averageResponseMs.compareTo(a.stat.averageResponseMs));

  IndexerRow? get mostFailing => byFailure().firstOrNull;

  IndexerRow? get slowest => bySpeed().firstOrNull;

  IndexerRow? get mostGrabbed {
    final grabbed = _sorted([
      for (final row in rows)
        if (row.stat.grabs > 0) row,
    ], (a, b) => b.stat.grabs.compareTo(a.stat.grabs));
    return grabbed.firstOrNull;
  }
}

final class AppRow {
  const AppRow({
    required this.name,
    required this.queries,
    required this.grabs,
  });

  final String? name;

  final int queries;

  final int grabs;
}

List<AppRow> appRows(List<IndexerAppStat> stats) {
  final groups = <String, List<IndexerAppStat>>{};
  for (final stat in stats) {
    if (stat.queries + stat.grabs <= 0) continue;
    groups.putIfAbsent((stat.app ?? '').toLowerCase(), () => []).add(stat);
  }
  final rows = [
    for (final group in groups.values)
      AppRow(
        name: (group.toList()..sort(_biggestFirst)).first.app,
        queries: group.fold(0, (sum, stat) => sum + stat.queries),
        grabs: group.fold(0, (sum, stat) => sum + stat.grabs),
      ),
  ];
  rows.sort((a, b) {
    if (a.queries != b.queries) return b.queries.compareTo(a.queries);
    if (a.grabs != b.grabs) return b.grabs.compareTo(a.grabs);
    if ((a.name == null) != (b.name == null)) return a.name == null ? 1 : -1;
    final named = (a.name ?? '').toLowerCase().compareTo(
      (b.name ?? '').toLowerCase(),
    );
    return named != 0 ? named : (a.name ?? '').compareTo(b.name ?? '');
  });
  return rows;
}

int _biggestFirst(IndexerAppStat a, IndexerAppStat b) {
  final size = (b.queries + b.grabs).compareTo(a.queries + a.grabs);
  return size != 0 ? size : (a.app ?? '').compareTo(b.app ?? '');
}

List<IndexerRow> _sorted(
  List<IndexerRow> rows,
  int Function(IndexerRow a, IndexerRow b) order,
) {
  final copy = [...rows];
  copy.sort((a, b) {
    final result = order(a, b);
    return result != 0 ? result : a.name.compareTo(b.name);
  });
  return copy;
}
