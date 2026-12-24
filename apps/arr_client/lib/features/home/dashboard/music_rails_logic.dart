library;

import 'package:core/core.dart';

import '../../calendar/service_answer.dart';
import '../../calendar/today.dart';
import 'dashboard_logic.dart';
import 'movie_logic.dart';

const newAlbumDays = 14;

const comingSoonDays = 14;

const musicRailLimit = 20;

List<ImportedItem> newAlbums(Iterable<ImportedItem> imports, DateTime now) =>
    newForYou(imports, now, days: newAlbumDays, limit: musicRailLimit);

List<CalendarEvent> comingSoon(Iterable<CalendarEvent> events, DateTime today) {
  final until = addDays(today, comingSoonDays);
  return upcomingReleases(
    [
      for (final event in events)
        if (dayOf(event.date).isBefore(until)) event,
    ],
    today,
    limit: musicRailLimit,
  );
}

DateTime? readSince<T>(ServiceAnswers<T> answers) {
  DateTime? oldest;
  for (final answer in answers) {
    final at = answer.fetchedAt;
    if (answer.failure == null || answer.value == null || at == null) continue;
    if (oldest == null || at.isBefore(oldest)) oldest = at;
  }
  return oldest;
}

List<({String id, String name})> staleServices<T>(ServiceAnswers<T> answers) =>
    [
      for (final answer in answers)
        if (answer.failure != null &&
            answer.value != null &&
            answer.fetchedAt != null)
          (id: answer.instanceId, name: answer.name),
    ];

ServiceAnswers<T> unreadOnly<T>(ServiceAnswers<T> answers) => [
  for (final answer in answers)
    if (answer.value == null) answer,
];
