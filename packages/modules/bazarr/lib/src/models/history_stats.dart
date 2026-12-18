library;

import 'package:core/core.dart';

const _largestCount = 1000000;
const _mostDays = 400;

enum HistoryStatsFrame {
  week(days: 7),
  month(days: 31);

  const HistoryStatsFrame({required this.days});

  final int days;
}

final class DownloadDay {
  const DownloadDay({
    required this.date,
    required this.movies,
    required this.episodes,
  });

  final String date;

  final int? movies;

  final int? episodes;

  int get total => (movies ?? 0) + (episodes ?? 0);
}

final class DownloadCounts {
  const DownloadCounts({
    required this.movies,
    required this.episodes,
    this.days = const [],
  });

  final int movies;

  final int episodes;

  final List<DownloadDay> days;

  int get total => movies + episodes;

  DownloadDay? get busiest {
    DownloadDay? best;
    for (final day in days) {
      if (day.total > 0 && (best == null || day.total > best.total)) {
        best = day;
      }
    }
    return best;
  }
}

final class HistoryStats {
  const HistoryStats({required this.week, required this.month});

  final DownloadCounts week;

  final DownloadCounts month;
}

final _day = RegExp(r'^\d{4}-\d{2}-\d{2}$');

Map<String, int> _perDay(Object? days) {
  if (days is! List<Object?>) {
    throw const FormatException('Statistics are not a list of days');
  }
  final counts = <String, int>{};
  for (final day in days.take(_mostDays)) {
    if (day is! JsonObject) continue;
    final date = day['date'];
    final count = day['count'];
    if (date is! String || !_day.hasMatch(date)) continue;
    if (count is! int || count < 0 || count > _largestCount) continue;
    counts[date] = (counts[date] ?? 0) + count;
  }
  return counts;
}

DownloadCounts readDownloadCounts(Object? json) {
  if (json is! JsonObject) {
    throw const FormatException('Statistics are not an object');
  }
  final movies = _perDay(json['movies']);
  final episodes = _perDay(json['series']);
  final dates = {...movies.keys, ...episodes.keys}.toList()..sort();
  return DownloadCounts(
    movies: movies.values.fold(0, (sum, count) => sum + count),
    episodes: episodes.values.fold(0, (sum, count) => sum + count),
    days: [
      for (final date in dates)
        DownloadDay(
          date: date,
          movies: movies[date],
          episodes: episodes[date],
        ),
    ],
  );
}
