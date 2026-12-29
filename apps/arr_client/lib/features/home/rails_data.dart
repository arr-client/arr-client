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

final class ImportGroup {
  const ImportGroup({
    required this.latest,
    required this.count,
    required this.atLeast,
    required this.series,
  });

  final FeedEntry<ImportedItem> latest;

  final int count;

  final bool atLeast;

  final ItemRef? series;

  String get title => several
      ? latest.value.groupTitle ?? latest.value.title
      : latest.value.title;

  String get openTitle => series == null
      ? latest.value.title
      : latest.value.groupTitle ?? latest.value.title;

  ItemRef? get target => series ?? latest.value.itemRef;

  MediaKind? get kind => target?.kind;

  bool get several => series != null && count > 1;
}

ItemRef? _seriesOf(ImportedItem item) {
  final parent = item.parentRef;
  return item.itemRef?.kind == MediaKind.episode &&
          parent != null &&
          parent.kind == MediaKind.series
      ? parent
      : null;
}

Set<String> _partialServices(ServiceAnswers<ImportedItem> answers) => {
  for (final answer in answers)
    if (answer.value case final RecentImports imports when imports.partial)
      answer.instanceId,
};

List<ImportGroup> _newest(
  ServiceAnswers<ImportedItem> answers,
  FeedKind kind,
  bool Function(DateTime importedAt) accepts,
) {
  final indexed =
      [
        for (final entry in _importsOf(answers, kind))
          if (accepts(entry.value.importedAt)) entry,
      ].indexed.toList()..sort((a, b) {
        final byTime = b.$2.value.importedAt.compareTo(a.$2.value.importedAt);
        return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
      });
  final partial = _partialServices(answers);
  final counts = <ItemRef, int>{};
  for (final (_, entry) in indexed) {
    if (_seriesOf(entry.value) case final series?) {
      counts.update(series, (count) => count + 1, ifAbsent: () => 1);
    }
  }
  final seen = <ItemRef>{};
  final groups = <ImportGroup>[];
  for (final (_, entry) in indexed) {
    final series = _seriesOf(entry.value);
    if (series != null && !seen.add(series)) continue;
    groups.add(
      ImportGroup(
        latest: entry,
        count: series == null ? 1 : counts[series]!,
        atLeast: series != null && partial.contains(entry.instanceId),
        series: series,
      ),
    );
    if (groups.length == feedRailLimit) break;
  }
  return groups;
}

List<ImportGroup> recentlyAddedGroups(
  ServiceAnswers<ImportedItem> answers,
  DateTime now,
) => _newest(answers, FeedKind.screen, _withinDays(now, recentlyAddedDays));

List<ImportGroup> newMusicGroups(
  ServiceAnswers<ImportedItem> answers,
  DateTime now,
) => _newest(answers, FeedKind.music, _withinDays(now, newAlbumDays));

List<ImportGroup> arrivedSinceGroups(
  ServiceAnswers<ImportedItem> answers,
  DateTime since,
) => _newest(
  answers,
  FeedKind.screen,
  (importedAt) => importedAt.isAfter(since),
);

bool Function(DateTime) _withinDays(DateTime now, int days) {
  final since = now.subtract(Duration(days: days));
  return (importedAt) => !importedAt.isBefore(since);
}

List<FeedEntry<ImportedItem>> recentlyAddedImports(
  ServiceAnswers<ImportedItem> answers,
  DateTime now,
) => [for (final group in recentlyAddedGroups(answers, now)) group.latest];

List<FeedEntry<ImportedItem>> newMusicImports(
  ServiceAnswers<ImportedItem> answers,
  DateTime now,
) => [for (final group in newMusicGroups(answers, now)) group.latest];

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
