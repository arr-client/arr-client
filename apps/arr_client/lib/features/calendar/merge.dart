library;

import 'package:core/core.dart';

import 'service_answer.dart';
import 'today.dart';

typedef DatedRelease = ({CalendarEvent event, String service});

typedef DatedImport = ({ImportedItem item, String service});

Map<DateTime, List<DatedRelease>> releasesByDay(
  ServiceAnswers<CalendarEvent> answers,
) {
  final releases = _ordered<CalendarEvent, DatedRelease>(
    answers,
    (event, service) => (event: event, service: service),
    (a, b) => a.event.date.compareTo(b.event.date),
  );
  final days = <DateTime, List<DatedRelease>>{};
  for (final release in releases) {
    (days[dayOf(release.event.date)] ??= []).add(release);
  }
  return days;
}

List<DatedImport> importsNewestFirst(ServiceAnswers<ImportedItem> answers) =>
    _ordered<ImportedItem, DatedImport>(
      answers,
      (item, service) => (item: item, service: service),
      (a, b) => b.item.importedAt.compareTo(a.item.importedAt),
    );

List<R> _ordered<T, R>(
  ServiceAnswers<T> answers,
  R Function(T value, String service) pair,
  int Function(R a, R b) compare,
) {
  final all = [
    for (final answer in answers)
      for (final value in answer.value ?? <T>[]) pair(value, answer.name),
  ];
  final indexed = all.indexed.toList()
    ..sort((a, b) {
      final order = compare(a.$2, b.$2);
      return order != 0 ? order : a.$1.compareTo(b.$1);
    });
  return [for (final (_, value) in indexed) value];
}
