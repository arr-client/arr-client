library;

import 'package:core/core.dart';

import '../../calendar/today.dart';
import 'dashboard_logic.dart';

ItemState releaseState(CalendarEvent event, DateTime today) =>
    event.state == ItemState.missing && dayOf(event.date).isAfter(today)
    ? ItemState.unreleased
    : event.state;

bool _notOutYet(CalendarEvent event, DateTime today) => switch (event.state) {
  ItemState.unreleased => true,
  ItemState.downloaded || ItemState.partial => false,
  ItemState.missing ||
  ItemState.downloading ||
  ItemState.needsAttention ||
  ItemState.unmonitored => dayOf(event.date).isAfter(today),
};

List<CalendarEvent> upcomingReleases(
  Iterable<CalendarEvent> events,
  DateTime today, {
  int limit = dashboardCardLimit,
}) {
  final coming = [
    for (final event in events)
      if (!dayOf(event.date).isBefore(today)) event,
  ];
  final indexed = coming.indexed.toList()
    ..sort((a, b) {
      final byDate = a.$2.date.compareTo(b.$2.date);
      return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
    });
  return [for (final (_, event) in indexed.take(limit)) event];
}

final class ReleaseDay {
  const ReleaseDay({
    required this.day,
    required this.total,
    required this.downloaded,
  });

  final DateTime day;
  final int total;
  final int downloaded;
}

final class MovieWeek {
  const MovieWeek._({
    required this.days,
    required this.byState,
    required this.byKind,
    required this.coming,
  });

  factory MovieWeek.of(
    Iterable<CalendarEvent> events,
    DateTime today,
    DateTime from,
  ) {
    final days = [for (var i = 0; i < 7; i++) addDays(from, i)];
    final total = List.filled(7, 0);
    final downloaded = List.filled(7, 0);
    final byState = <ItemState, int>{};
    final byKind = <CalendarDateKind, int>{};
    var coming = 0;
    for (final event in events) {
      final index = days.indexOf(dayOf(event.date));
      if (index < 0) continue;
      final state = releaseState(event, today);
      total[index]++;
      if (_notOutYet(event, today)) coming++;
      if (state == ItemState.downloaded) downloaded[index]++;
      byState.update(state, (count) => count + 1, ifAbsent: () => 1);
      byKind.update(event.dateKind, (count) => count + 1, ifAbsent: () => 1);
    }
    return MovieWeek._(
      days: [
        for (var i = 0; i < 7; i++)
          ReleaseDay(day: days[i], total: total[i], downloaded: downloaded[i]),
      ],
      byState: byState,
      byKind: byKind,
      coming: coming,
    );
  }

  final List<ReleaseDay> days;
  final Map<ItemState, int> byState;
  final Map<CalendarDateKind, int> byKind;

  int count(ItemState state) => byState[state] ?? 0;

  int get total => byState.values.fold(0, (sum, count) => sum + count);

  final int coming;

  int get released => total - coming;

  int get downloaded => count(ItemState.downloaded);

  int get missing => count(ItemState.missing);

  int get percentDownloaded => percentOf(downloaded, released);

  int get busiestDay =>
      days.fold(0, (most, day) => day.total > most ? day.total : most);

  int kind(CalendarDateKind kind) => byKind[kind] ?? 0;
}

final class MovieStats {
  const MovieStats._({
    required this.movies,
    required this.monitored,
    required this.onDisk,
    required this.missing,
    required this.downloading,
    required this.sizeOnDisk,
  });

  factory MovieStats.of(Iterable<LibraryItem> library) {
    var movies = 0;
    var monitored = 0;
    var onDisk = 0;
    var missing = 0;
    var downloading = 0;
    var size = 0;
    for (final item in library) {
      movies++;
      if (item.monitored) monitored++;
      if (item is Movie && item.hasFile) {
        onDisk++;
        size += item.sizeOnDisk;
      }
      switch (item.state) {
        case ItemState.missing:
          missing++;
        case ItemState.downloading:
          downloading++;
        case ItemState.downloaded ||
            ItemState.partial ||
            ItemState.needsAttention ||
            ItemState.unreleased ||
            ItemState.unmonitored:
      }
    }
    return MovieStats._(
      movies: movies,
      monitored: monitored,
      onDisk: onDisk,
      missing: missing,
      downloading: downloading,
      sizeOnDisk: size,
    );
  }

  final int movies;
  final int monitored;
  final int onDisk;
  final int missing;
  final int downloading;
  final int sizeOnDisk;
}

List<QueueItem> needingAttention(Iterable<QueueItem> queue) => [
  for (final item in queue)
    if (QueueEffect.of(item) == QueueEffect.needsAttention) item,
];

int healthErrors(Iterable<HealthIssue> issues) =>
    issues.where((issue) => issue.level == HealthLevel.error).length;
