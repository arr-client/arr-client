library;

import 'package:core/core.dart';

import '../calendar/service_answer.dart';
import '../calendar/today.dart';
import '../library/library_entry.dart';
import '../library/library_query.dart';
import 'dashboard/dashboard_logic.dart';
import 'rails_data.dart';
import 'tonight_pick.dart';

const serviceRailLimit = 20;

const serviceWeekDays = 7;

const serviceShelfLimit = 20;

const serviceNextUpLimit = 10;

bool pickHasArtwork(TonightPick pick, ArtworkLoader? loader) {
  if (loader == null) return false;
  for (final image in pick.images) {
    final usable =
        image.type == MediaImageType.fanart ||
        image.type == MediaImageType.poster ||
        image.type == MediaImageType.cover;
    if (usable && loader.image(image) != null) return true;
  }
  return false;
}

TonightPick? serviceHero({
  required ServiceAnswers<CalendarEvent>? events,
  required ServiceAnswers<ImportedItem>? imports,
  required DateTime now,
  required DateTime today,
  required ArtworkLoader? artwork,
}) {
  final picks = tonightPicks(
    events: pickEvents(events),
    imports: pickImports(imports),
    now: now,
  );
  return tonightHero([
    for (final pick in picks)
      if (pickHasArtwork(pick, artwork)) pick,
  ], tonightSeed(today));
}

List<FeedEntry<CalendarEvent>> thisWeekEvents(
  ServiceAnswers<CalendarEvent> answers,
  DateTime today,
) {
  final until = addDays(today, serviceWeekDays);
  final indexed =
      [
        for (final answer in answers)
          for (final event in answer.value ?? const <CalendarEvent>[])
            if (!dayOf(event.date).isBefore(today) &&
                dayOf(event.date).isBefore(until))
              (instanceId: answer.instanceId, value: event),
      ].indexed.toList()..sort((a, b) {
        final byDate = a.$2.value.date.compareTo(b.$2.value.date);
        return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
      });
  return [for (final (_, entry) in indexed.take(serviceRailLimit)) entry];
}

List<FeedEntry<CalendarEvent>> nextUpEvents(
  ServiceAnswers<CalendarEvent> answers,
  DateTime now,
) {
  final slots = <(String, CalendarEvent)>[
    for (final answer in answers)
      for (final slot in nowAndNext(
        answer.value ?? const <CalendarEvent>[],
        now,
        limit: serviceRailLimit * 10,
      ))
        (answer.instanceId, slot.event),
  ];
  final seen = <(String, String)>{};
  final next = <FeedEntry<CalendarEvent>>[];
  for (final (instanceId, event) in slots) {
    final series = event.groupTitle ?? event.title;
    if (!seen.add((instanceId, series))) continue;
    next.add((instanceId: instanceId, value: event));
    if (next.length == serviceNextUpLimit) break;
  }
  return next;
}

List<ImportGroup> serviceAdded(
  ServiceAnswers<ImportedItem> answers,
  DateTime now, {
  required bool music,
}) => music ? newMusicGroups(answers, now) : recentlyAddedGroups(answers, now);

List<LibraryItem> libraryShelf(
  List<LibraryItem> items,
  LibrarySort sort, {
  LibraryOrdering? ordering,
  LibraryNames names = const LibraryNames(),
  int limit = serviceShelfLimit,
}) {
  final sorted = sortEntries(
    [for (final item in items) LibraryEntry(item, ordering: ordering)],
    sort,
    names: (_) => names,
    offered: LibrarySortField.offered(ordering),
  );
  return [for (final entry in sorted.take(limit)) entry.item];
}

bool anyFailed<T>(ServiceAnswers<T>? answers) =>
    answers != null && answers.any((answer) => answer.failure != null);
