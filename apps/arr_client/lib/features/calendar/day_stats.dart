library;

import 'package:core/core.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'marker_state.dart';
import 'merge.dart';

final class DayStats {
  const DayStats._(this._counts);

  static const empty = DayStats._({});

  factory DayStats.of(Iterable<CalendarEvent> releases, {DateTime? now}) {
    final counts = <MarkerState, int>{};
    for (final release in releases) {
      counts.update(
        MarkerState.ofEvent(release, now),
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    return DayStats._(counts);
  }

  final Map<MarkerState, int> _counts;

  int operator [](MarkerState state) => _counts[state] ?? 0;

  int get total => _counts.values.fold(0, (sum, count) => sum + count);

  int get downloaded => this[MarkerState.downloaded];

  DayStats operator +(DayStats other) => DayStats._({
    for (final state in MarkerState.values)
      if (this[state] + other[state] > 0) state: this[state] + other[state],
  });

  String describe(AppLocalizations strings) {
    return [
      strings.calendarReleaseCount(total),
      if (total > 0)
        for (final state in MarkerState.values)
          if (this[state] > 0) state.label(strings, this[state]),
    ].join(', ');
  }
}

Map<DateTime, DayStats> statsByDay(
  Map<DateTime, List<DatedRelease>> byDay, {
  DateTime? now,
}) => {
  for (final MapEntry(:key, :value) in byDay.entries)
    key: DayStats.of([for (final release in value) release.event], now: now),
};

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
