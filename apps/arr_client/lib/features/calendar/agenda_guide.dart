library;

import 'package:core/core.dart';

import 'merge.dart';

const tonightStartsAt = 17;

bool hasAirTime(CalendarEvent event) =>
    event.dateKind == CalendarDateKind.airDate;

typedef TonightWindow = ({DateTime from, DateTime to});

TonightWindow tonightOf(DateTime day) {
  final local = day.toLocal();
  return (
    from: DateTime(local.year, local.month, local.day, tonightStartsAt),
    to: DateTime(local.year, local.month, local.day + 1),
  );
}

bool isTonight(CalendarEvent event, DateTime day) {
  if (!hasAirTime(event)) return false;
  final window = tonightOf(day);
  return !event.date.isBefore(window.from) && event.date.isBefore(window.to);
}

typedef GuideDay = ({
  List<DatedRelease> allDay,
  List<DatedRelease> aired,
  List<DatedRelease> next,
});

GuideDay guideDay(List<DatedRelease> releases, DateTime now) {
  final allDay = <DatedRelease>[];
  final aired = <DatedRelease>[];
  final next = <DatedRelease>[];
  for (final release in releases) {
    final event = release.event;
    if (!hasAirTime(event)) {
      allDay.add(release);
    } else if (event.date.isBefore(now)) {
      aired.add(release);
    } else {
      next.add(release);
    }
  }
  return (allDay: allDay, aired: aired, next: next);
}

DateTime? nextBusyDay(DateTime today, Iterable<DateTime> busy) {
  DateTime? found;
  for (final day in busy) {
    if (!day.isAfter(today)) continue;
    if (found == null || day.isBefore(found)) found = day;
  }
  return found;
}
