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

typedef UnlistedRelease = ({
  DiscoveryTitle title,
  String instanceId,
  String service,
});

bool isHeldOrAsked(DiscoveryTitle title) =>
    title.availability != Availability.unknown ||
    title.availability4k != Availability.unknown ||
    title.requestStatus != null ||
    title.requestStatus4k != null ||
    title.hasActiveRequest ||
    title.requests.isNotEmpty;

Map<DateTime, List<UnlistedRelease>> unlistedByDay(
  ServiceAnswers<DiscoveryTitle>? answers,
  Iterable<CalendarEvent> library, {
  required DateTime from,
  required DateTime to,
}) {
  String name(String text) =>
      text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  final held = <(bool, String)>{
    for (final event in library)
      (
        event.itemRef.kind == MediaKind.movie,
        name(event.groupTitle ?? event.title),
      ),
  };
  final seen = <(String, DiscoveryMediaType, int)>{};
  final found = <UnlistedRelease>[];
  for (final answer in answers ?? <ServiceAnswer<DiscoveryTitle>>[]) {
    for (final title in answer.value ?? <DiscoveryTitle>[]) {
      final date = title.releaseDate;
      if (date == null || isHeldOrAsked(title)) continue;
      final day = localDay(date);
      if (day.isBefore(from) || !day.isBefore(to)) continue;
      if (held.contains((
        title.mediaType == DiscoveryMediaType.movie,
        name(title.title),
      ))) {
        continue;
      }
      if (!seen.add((answer.instanceId, title.mediaType, title.tmdbId))) {
        continue;
      }
      found.add((
        title: title,
        instanceId: answer.instanceId,
        service: answer.name,
      ));
    }
  }
  final indexed = found.indexed.toList()
    ..sort((a, b) {
      final byDate = localDay(a.$2.title.releaseDate!)
          .compareTo(localDay(b.$2.title.releaseDate!));
      if (byDate != 0) return byDate;
      final byName = a.$2.title.title.toLowerCase().compareTo(
        b.$2.title.title.toLowerCase(),
      );
      return byName != 0 ? byName : a.$1.compareTo(b.$1);
    });
  final days = <DateTime, List<UnlistedRelease>>{};
  for (final (_, release) in indexed) {
    (days[localDay(release.title.releaseDate!)] ??= []).add(release);
  }
  return days;
}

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
