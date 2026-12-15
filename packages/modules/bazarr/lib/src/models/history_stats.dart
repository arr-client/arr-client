library;

import 'package:core/core.dart';

const _largestCount = 1000000;
const _mostDays = 400;

enum HistoryStatsFrame { week, month }

final class DownloadCounts {
  const DownloadCounts({required this.movies, required this.episodes});

  final int movies;

  final int episodes;
}

final class HistoryStats {
  const HistoryStats({required this.week, required this.month});

  final DownloadCounts week;

  final DownloadCounts month;
}

final _day = RegExp(r'^\d{4}-\d{2}-\d{2}$');

int _total(Object? days) {
  if (days is! List<Object?>) {
    throw const FormatException('Statistics are not a list of days');
  }
  final counts = <String, int>{};
  for (final day in days) {
    if (counts.length >= _mostDays) break;
    if (day is! JsonObject) continue;
    final date = day['date'];
    final count = day['count'];
    if (date is! String || !_day.hasMatch(date)) continue;
    if (count is! int || count < 0 || count > _largestCount) continue;
    counts.putIfAbsent(date, () => count);
  }
  return counts.values.fold(0, (sum, count) => sum + count);
}

DownloadCounts readDownloadCounts(Object? json) {
  if (json is! JsonObject) {
    throw const FormatException('Statistics are not an object');
  }
  return DownloadCounts(
    movies: _total(json['movies']),
    episodes: _total(json['series']),
  );
}
