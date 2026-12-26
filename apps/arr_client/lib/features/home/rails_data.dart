library;

import 'package:core/core.dart';

import '../calendar/service_answer.dart';
import '../calendar/today.dart';
import 'dashboard/music_rails_logic.dart';

const feedRailLimit = 20;

const recentlyAddedDays = 14;

const comingSoonScreenDays = 30;

typedef FeedEntry<T> = ({String instanceId, T value});

enum FeedKind { screen, music }

FeedKind feedKindOf(MediaKind? kind) => switch (kind) {
  MediaKind.artist || MediaKind.album || MediaKind.track => FeedKind.music,
  _ => FeedKind.screen,
};

List<FeedEntry<T>> _entries<T>(ServiceAnswers<T> answers) => [
  for (final answer in answers)
    for (final value in answer.value ?? <T>[])
      (instanceId: answer.instanceId, value: value),
];

List<FeedEntry<CalendarEvent>> _eventsOf(
  ServiceAnswers<CalendarEvent> answers,
  FeedKind kind,
) => [
  for (final entry in _entries(answers))
    if (feedKindOf(entry.value.itemRef.kind) == kind) entry,
];

List<FeedEntry<ImportedItem>> _importsOf(
  ServiceAnswers<ImportedItem> answers,
  FeedKind kind,
) => [
  for (final entry in _entries(answers))
    if (feedKindOf(entry.value.itemRef?.kind) == kind) entry,
];

List<FeedEntry<CalendarEvent>> _byDate(
  Iterable<FeedEntry<CalendarEvent>> events,
  int limit,
) {
  final indexed = events.indexed.toList()
    ..sort((a, b) {
      final byDate = a.$2.value.date.compareTo(b.$2.value.date);
      return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
    });
  return [for (final (_, entry) in indexed.take(limit)) entry];
}

List<FeedEntry<CalendarEvent>> tonightEvents(
  ServiceAnswers<CalendarEvent> answers,
  DateTime today,
) => _byDate([
  for (final entry in _eventsOf(answers, FeedKind.screen))
    if (dayOf(entry.value.date) == today) entry,
], feedRailLimit);

List<FeedEntry<CalendarEvent>> comingSoonEvents(
  ServiceAnswers<CalendarEvent> answers,
  DateTime today,
) {
  final until = addDays(today, comingSoonScreenDays);
  return _byDate([
    for (final entry in _eventsOf(answers, FeedKind.screen))
      if (dayOf(entry.value.date).isAfter(today) &&
          dayOf(entry.value.date).isBefore(until))
        entry,
  ], feedRailLimit);
}

List<FeedEntry<CalendarEvent>> musicComingEvents(
  ServiceAnswers<CalendarEvent> answers,
  DateTime today,
) {
  final until = addDays(today, comingSoonDays);
  return _byDate([
    for (final entry in _eventsOf(answers, FeedKind.music))
      if (!dayOf(entry.value.date).isBefore(today) &&
          dayOf(entry.value.date).isBefore(until))
        entry,
  ], feedRailLimit);
}

List<FeedEntry<ImportedItem>> _newest(
  Iterable<FeedEntry<ImportedItem>> imports,
  DateTime now,
  int days,
) {
  final since = now.subtract(Duration(days: days));
  final indexed =
      [
        for (final entry in imports)
          if (!entry.value.importedAt.isBefore(since)) entry,
      ].indexed.toList()..sort((a, b) {
        final byTime = b.$2.value.importedAt.compareTo(a.$2.value.importedAt);
        return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
      });
  return [for (final (_, entry) in indexed.take(feedRailLimit)) entry];
}

List<FeedEntry<ImportedItem>> recentlyAddedImports(
  ServiceAnswers<ImportedItem> answers,
  DateTime now,
) => _newest(_importsOf(answers, FeedKind.screen), now, recentlyAddedDays);

List<FeedEntry<ImportedItem>> newMusicImports(
  ServiceAnswers<ImportedItem> answers,
  DateTime now,
) => _newest(_importsOf(answers, FeedKind.music), now, newAlbumDays);

ItemState? posterStateOf(ItemState state) => switch (state) {
  ItemState.downloaded => ItemState.downloaded,
  ItemState.partial => ItemState.partial,
  ItemState.downloading || ItemState.needsAttention => ItemState.downloading,
  ItemState.missing || ItemState.unreleased || ItemState.unmonitored => null,
};

ServiceFailure? _failureOf<T>(ServiceAnswers<T>? answers) {
  for (final answer in answers ?? <ServiceAnswer<T>>[]) {
    if (answer.failure != null) return answer.failure;
  }
  return null;
}

ServiceFailure? firstFeedFailure(
  ServiceAnswers<CalendarEvent>? events,
  ServiceAnswers<ImportedItem>? read,
) => _failureOf(events) ?? _failureOf(read);

bool anyStillLoading<T>(ServiceAnswers<T>? answers) =>
    answers != null &&
    answers.any((answer) => answer.loading && answer.value == null);
