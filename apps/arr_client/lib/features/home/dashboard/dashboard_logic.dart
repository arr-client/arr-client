library;

import 'package:core/core.dart';

import '../../calendar/today.dart';

const newForYouDays = 7;

const dashboardCardLimit = 10;

const missingShelfLimit = 8;

bool _onTheShelf(LibraryItem item, DateTime now) => switch (item) {
  Episode(:final airDateUtc?) =>
    item.monitored &&
        item.state == ItemState.missing &&
        !airDateUtc.isAfter(now),
  Album() =>
    item.monitored &&
        (item.state == ItemState.missing || item.state == ItemState.partial),
  Book() => item.monitored && item.state == ItemState.missing,
  Movie() => item.monitored && item.state == ItemState.missing,
  _ => false,
};

DateTime? movieReleaseDate(Movie movie) {
  for (final date in [
    movie.digitalRelease,
    movie.physicalRelease,
    movie.inCinemas,
  ]) {
    if (date != null && date.year >= 1900) return date;
  }
  return null;
}

DateTime? _shelfDate(LibraryItem item) => switch (item) {
  Episode(:final airDateUtc) => airDateUtc,
  Album(:final releaseDate) => releaseDate,
  Book(:final releaseDate) => releaseDate,
  Movie() => movieReleaseDate(item),
  _ => null,
};

List<LibraryItem> missingShelf(
  Iterable<LibraryItem> items,
  DateTime now, {
  int limit = missingShelfLimit,
}) {
  final listed = <(int, LibraryItem)>[
    for (final (index, item) in items.indexed)
      if (_onTheShelf(item, now)) (index, item),
  ];
  listed.sort((a, b) {
    final first = _shelfDate(a.$2);
    final second = _shelfDate(b.$2);
    final byDate = switch ((first, second)) {
      (null, null) => 0,
      (null, _) => 1,
      (_, null) => -1,
      (final first?, final second?) => second.compareTo(first),
    };
    return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
  });
  return [for (final (_, item) in listed.take(limit)) item];
}

int percentOf(int part, int whole) {
  if (whole <= 0 || part <= 0) return 0;
  if (part >= whole) return 100;
  return (part * 100 ~/ whole).clamp(1, 99);
}

bool isOnAir(CalendarEvent event, DateTime now) =>
    event.status(now) == CalendarStatus.onAir;

typedef AirSlot = ({CalendarEvent event, bool onAir});

List<AirSlot> nowAndNext(
  Iterable<CalendarEvent> events,
  DateTime now, {
  int limit = dashboardCardLimit,
}) {
  final slots = [
    for (final event in events)
      if (isOnAir(event, now))
        (event: event, onAir: true)
      else if (event.date.isAfter(now))
        (event: event, onAir: false),
  ];
  final indexed = slots.indexed.toList()
    ..sort((a, b) {
      final byDate = a.$2.event.date.compareTo(b.$2.event.date);
      return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
    });
  return [for (final (_, slot) in indexed.take(limit)) slot];
}

List<ImportedItem> newForYou(
  Iterable<ImportedItem> imports,
  DateTime now, {
  int days = newForYouDays,
  int limit = dashboardCardLimit,
}) {
  final since = now.subtract(Duration(days: days));
  final recent = [
    for (final item in imports)
      if (!item.importedAt.isBefore(since)) item,
  ];
  final indexed = recent.indexed.toList()
    ..sort((a, b) {
      final byTime = b.$2.importedAt.compareTo(a.$2.importedAt);
      return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
    });
  return [for (final (_, item) in indexed.take(limit)) item];
}

CalendarStatus calendarStatusOf(CalendarEvent event, DateTime now) =>
    event.status(now) ??
    switch (event.state) {
      ItemState.downloaded => CalendarStatus.downloaded,
      ItemState.missing || ItemState.needsAttention => CalendarStatus.missing,
      ItemState.downloading => CalendarStatus.downloading,
      ItemState.unmonitored => CalendarStatus.unmonitored,
      ItemState.partial || ItemState.unreleased => CalendarStatus.unaired,
    };

final class WeekDay {
  const WeekDay({
    required this.day,
    required this.aired,
    required this.downloaded,
  });

  final DateTime day;
  final int aired;
  final int downloaded;
}

final class WeekStats {
  const WeekStats._({
    required this.days,
    required this.aired,
    required this.downloaded,
    required this.missing,
    required this.downloading,
    required this.onAir,
  });

  factory WeekStats.of(
    Iterable<CalendarEvent> events,
    DateTime now,
    DateTime from,
  ) {
    final aired = List.filled(7, 0);
    final downloaded = List.filled(7, 0);
    var missing = 0;
    var downloading = 0;
    var onAir = 0;
    final days = [for (var i = 0; i < 7; i++) addDays(from, i)];
    for (final event in events) {
      if (event.date.isAfter(now)) continue;
      final index = days.indexOf(dayOf(event.date));
      if (index < 0) continue;
      aired[index]++;
      switch (calendarStatusOf(event, now)) {
        case CalendarStatus.downloaded:
          downloaded[index]++;
        case CalendarStatus.missing:
          missing++;
        case CalendarStatus.downloading:
          downloading++;
        case CalendarStatus.onAir:
          onAir++;
        case CalendarStatus.unmonitored || CalendarStatus.unaired:
      }
    }
    return WeekStats._(
      days: [
        for (var i = 0; i < 7; i++)
          WeekDay(day: days[i], aired: aired[i], downloaded: downloaded[i]),
      ],
      aired: aired.fold(0, (sum, count) => sum + count),
      downloaded: downloaded.fold(0, (sum, count) => sum + count),
      missing: missing,
      downloading: downloading,
      onAir: onAir,
    );
  }

  final List<WeekDay> days;
  final int aired;
  final int downloaded;
  final int missing;
  final int downloading;
  final int onAir;

  int get unmonitored => aired - downloaded - missing - downloading - onAir;

  int get percentDownloaded => percentOf(downloaded, aired);

  int get busiestDay =>
      days.fold(0, (most, day) => day.aired > most ? day.aired : most);
}
