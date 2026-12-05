/// The numbers of the calendar's day cells, strip and chart, counted from the
/// releases already read.
library;

import 'package:core/core.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'marker_state.dart';
import 'merge.dart';

/// How many releases of each [MarkerState] a day or a range has.
final class DayStats {
  const DayStats._(this._counts);

  /// Nothing.
  static const empty = DayStats._({});

  /// The counts of [releases].
  factory DayStats.of(Iterable<CalendarEvent> releases) {
    final counts = <MarkerState, int>{};
    for (final release in releases) {
      counts.update(
        MarkerState.of(release.state),
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    return DayStats._(counts);
  }

  final Map<MarkerState, int> _counts;

  int operator [](MarkerState state) => _counts[state] ?? 0;

  /// All releases.
  int get total => _counts.values.fold(0, (sum, count) => sum + count);

  /// Those whose files are all present.
  int get downloaded => this[MarkerState.downloaded];

  /// The sum of two.
  DayStats operator +(DayStats other) => DayStats._({
    for (final state in MarkerState.values)
      if (this[state] + other[state] > 0) state: this[state] + other[state],
  });

  /// The counts in words, for a screen reader and a tooltip: "3 releases, 2
  /// downloaded, 1 missing". Only states that have releases are named.
  String describe(AppLocalizations strings) {
    return [
      strings.calendarReleaseCount(total),
      if (total > 0)
        for (final state in MarkerState.values)
          if (this[state] > 0) state.label(strings, this[state]),
    ].join(', ');
  }
}

/// The stats of each day that has releases.
Map<DateTime, DayStats> statsByDay(Map<DateTime, List<DatedRelease>> byDay) => {
  for (final MapEntry(:key, :value) in byDay.entries)
    key: DayStats.of([for (final release in value) release.event]),
};

/// The stats of the days [from] up to, but not including, [to].
DayStats statsOfRange(
  Map<DateTime, DayStats> byDay,
  DateTime from,
  DateTime to,
) {
  var sum = DayStats.empty;
  for (final MapEntry(:key, :value) in byDay.entries) {
    if (!key.isBefore(from) && key.isBefore(to)) sum += value;
  }
  return sum;
}
