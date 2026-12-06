library;

import 'package:core/core.dart';

import 'service_answer.dart';
import 'today.dart';

typedef DatedRelease = ({
  CalendarEvent event,
  String service,
  List<CalendarEvent> members,
});

typedef DatedImport = ({ImportedItem item, String service});

Map<DateTime, List<DatedRelease>> releasesByDay(
  ServiceAnswers<CalendarEvent> answers, {
  CalendarOptions options = const CalendarOptions(),
}) {
  final releases = _ordered<CalendarEvent, DatedRelease>(
    answers,
    (event, service) => (event: event, service: service, members: [event]),
    (a, b) => a.event.date.compareTo(b.event.date),
  ).where((release) => shownWith(options, release.event)).toList();
  final days = <DateTime, List<DatedRelease>>{};
  for (final release in releases) {
    (days[dayOf(release.event.date)] ??= []).add(release);
  }
  return days;
}

bool shownWith(CalendarOptions options, CalendarEvent event) {
  final slot = event.slot;
  if (slot != null && options.premieresOnly && !slot.isPremiere) return false;
  final chosen = {
    for (final id in options.tags)
      if (id.instanceId == event.itemRef.instanceId) id.optionId,
  };
  final tags = slot?.tagIds ?? event.tagIds;
  if (chosen.isNotEmpty && tags != null && !tags.any(chosen.contains)) {
    return false;
  }
  return true;
}

List<DatedRelease> collapsedReleases(List<DatedRelease> day) {
  final firsts = <(String, Object), int>{};
  final result = <DatedRelease>[];
  for (final release in day) {
    final event = release.event;
    final slot = event.slot;
    if (slot == null) {
      result.add(release);
      continue;
    }
    final key = (
      event.itemRef.instanceId,
      slot.seriesId ?? event.groupTitle ?? event.title,
    );
    final at = firsts[key];
    if (at == null) {
      firsts[key] = result.length;
      result.add(release);
    } else {
      final first = result[at];
      result[at] = (
        event: first.event,
        service: first.service,
        members: [...first.members, event],
      );
    }
  }
  return result;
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
