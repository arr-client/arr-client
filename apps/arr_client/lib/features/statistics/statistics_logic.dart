library;

import 'package:core/core.dart';

import '../calendar/today.dart';
import '../home/dashboard/dashboard_logic.dart';

const topGroupLimit = 8;

const activityWindowDays = 90;

enum ActivityRange {
  week(7),
  month(30),
  quarter(90);

  const ActivityRange(this.days);

  final int days;

  bool get weekly => days > 30;
}

final class OtherGroup {
  const OtherGroup();
}

const otherGroup = OtherGroup();

final class StatGroup {
  const StatGroup({
    required this.key,
    required this.count,
    required this.files,
    required this.size,
  });

  final Object key;
  final int count;
  final int files;
  final int size;
}

const mostMissingSeriesLimit = 10;

typedef SeriesGap = ({
  ItemRef ref,
  String title,
  List<MediaImage> images,
  int missing,
  int wanted,
});

int _positive(int value) => value < 0 ? 0 : value;

int wantedEpisodesOf(Series series) =>
    series.seasons.fold(0, (sum, season) => sum + season.episodeCount);

int missingEpisodesOf(Series series) =>
    _positive(wantedEpisodesOf(series) - series.episodeFileCount);

final class LibraryStats {
  const LibraryStats._({
    required this.seriesCount,
    required this.monitoredSeries,
    required this.completeSeries,
    required this.seasonCount,
    required this.completeSeasons,
    required this.totalEpisodes,
    required this.monitoredEpisodes,
    required this.episodeFiles,
    required this.missing,
    required this.sizeOnDisk,
    required this.byStatus,
    required this.byType,
    required this.byProfile,
    required this.byTag,
    required this.byNetwork,
    required this.byGenre,
    required this.missingRanked,
    required this.unmonitoredMissing,
  });

  factory LibraryStats.of(Iterable<Series> library) {
    var monitoredSeries = 0;
    var completeSeries = 0;
    var seasonCount = 0;
    var completeSeasons = 0;
    var total = 0;
    var wanted = 0;
    var files = 0;
    var size = 0;
    var count = 0;
    var unmonitoredGap = 0;
    final gaps = <SeriesGap>[];
    final status = <SeriesStatus, int>{};
    final type = <SeriesType, int>{};
    for (final series in library) {
      count++;
      if (series.monitored) monitoredSeries++;
      final gap = missingEpisodesOf(series);
      if (gap > 0) {
        if (series.monitored) {
          gaps.add((
            ref: series.ref,
            title: series.title,
            images: series.images,
            missing: gap,
            wanted: wantedEpisodesOf(series),
          ));
        } else {
          unmonitoredGap += gap;
        }
      }
      final seriesWanted = wantedEpisodesOf(series);
      for (final season in series.seasons) {
        if (season.number <= 0) continue;
        seasonCount++;
        if (season.episodeCount > 0 &&
            season.episodeFileCount >= season.episodeCount) {
          completeSeasons++;
        }
      }
      for (final season in series.seasons) {
        total += season.totalEpisodeCount;
      }
      wanted += seriesWanted;
      files += series.episodeFileCount;
      size += series.sizeOnDisk;
      if (seriesWanted > 0 && series.episodeFileCount >= seriesWanted) {
        completeSeries++;
      }
      status.update(series.status, (n) => n + 1, ifAbsent: () => 1);
      type.update(series.seriesType, (n) => n + 1, ifAbsent: () => 1);
    }
    return LibraryStats._(
      seriesCount: count,
      monitoredSeries: monitoredSeries,
      completeSeries: completeSeries,
      seasonCount: seasonCount,
      completeSeasons: completeSeasons,
      totalEpisodes: total,
      monitoredEpisodes: wanted,
      episodeFiles: files,
      missing: _positive(wanted - files),
      sizeOnDisk: size,
      byStatus: status,
      byType: type,
      byProfile: _groups<int>(null, library, (series) {
        final id = series.qualityProfileId;
        return id == null ? const [] : [id];
      }),
      byTag: _groups<int>(null, library, (series) => series.tagIds),
      byNetwork: _groups<String>(topGroupLimit, library, (series) {
        final network = series.network?.trim();
        return network == null || network.isEmpty ? const [] : [network];
      }),
      byGenre: _groups<String>(
        topGroupLimit,
        library,
        (series) => series.genres.toSet(),
      ),
      missingRanked: gaps
        ..sort((a, b) {
          final byGap = b.missing.compareTo(a.missing);
          return byGap != 0 ? byGap : a.title.compareTo(b.title);
        }),
      unmonitoredMissing: unmonitoredGap,
    );
  }

  final int seriesCount;
  final int monitoredSeries;
  final int completeSeries;
  final int seasonCount;
  final int completeSeasons;
  final int totalEpisodes;
  final int monitoredEpisodes;
  final int episodeFiles;
  final int missing;
  final int sizeOnDisk;
  final Map<SeriesStatus, int> byStatus;
  final Map<SeriesType, int> byType;
  final List<StatGroup> byProfile;
  final List<StatGroup> byTag;
  final List<StatGroup> byNetwork;
  final List<StatGroup> byGenre;
  final List<SeriesGap> missingRanked;
  final int unmonitoredMissing;

  List<SeriesGap> get mostMissing =>
      missingRanked.take(mostMissingSeriesLimit).toList();

  int get otherMissingSeries => missingRanked.length - mostMissing.length;

  int get downloadedEpisodes => episodeFiles;

  int get notWanted => _positive(totalEpisodes - episodeFiles - missing);

  int get percentOfAll => percentOf(episodeFiles, totalEpisodes);

  int get percentComplete {
    return percentOf(episodeFiles, episodeFiles + missing);
  }

  int get averageEpisodeSize =>
      episodeFiles == 0 ? 0 : (sizeOnDisk / episodeFiles).round();
}

List<StatGroup> _groups<K extends Object>(
  int? limit,
  Iterable<Series> library,
  Iterable<K> Function(Series series) keys,
) => statGroups<K, Series>(
  limit,
  library,
  keys,
  files: (series) => series.episodeFileCount,
  size: (series) => series.sizeOnDisk,
);

List<StatGroup> statGroups<K extends Object, T>(
  int? limit,
  Iterable<T> items,
  Iterable<K> Function(T item) keys, {
  required int Function(T item) files,
  required int Function(T item) size,
}) {
  final counts = <K, int>{};
  final fileCounts = <K, int>{};
  final sizes = <K, int>{};
  for (final item in items) {
    for (final key in keys(item)) {
      counts.update(key, (n) => n + 1, ifAbsent: () => 1);
      fileCounts.update(
        key,
        (n) => n + files(item),
        ifAbsent: () => files(item),
      );
      sizes.update(key, (n) => n + size(item), ifAbsent: () => size(item));
    }
  }
  final groups = [
    for (final key in counts.keys)
      StatGroup(
        key: key,
        count: counts[key]!,
        files: fileCounts[key]!,
        size: sizes[key]!,
      ),
  ];
  groups.sort((a, b) {
    final byCount = b.count.compareTo(a.count);
    if (byCount != 0) return byCount;
    final bySize = b.size.compareTo(a.size);
    return bySize != 0 ? bySize : '${a.key}'.compareTo('${b.key}');
  });
  if (limit == null || groups.length <= limit) return groups;
  final top = groups.take(limit).toList();
  final shown = {for (final group in top) group.key};
  var count = 0;
  var otherFiles = 0;
  var otherSize = 0;
  for (final item in items) {
    if (keys(item).every(shown.contains)) continue;
    count++;
    otherFiles += files(item);
    otherSize += size(item);
  }
  return [
    ...top,
    StatGroup(
      key: otherGroup,
      count: count,
      files: otherFiles,
      size: otherSize,
    ),
  ];
}

final class ActivityBucket {
  const ActivityBucket({
    required this.start,
    required this.days,
    required this.aired,
    required this.downloaded,
    required this.missing,
    required this.imports,
    required this.bytes,
  });

  final DateTime start;
  final int days;
  final int aired;
  final int downloaded;
  final int missing;
  final int imports;
  final int bytes;
}

int _daysBack(DateTime today, DateTime day) => DateTime.utc(
  today.year,
  today.month,
  today.day,
).difference(DateTime.utc(day.year, day.month, day.day)).inDays;

final class ActivityStats {
  const ActivityStats._({
    required this.range,
    required this.buckets,
    required this.sized,
  });

  factory ActivityStats.of({
    required ActivityRange range,
    required DateTime now,
    Iterable<CalendarEvent>? events,
    Iterable<HistoryEvent>? history,
  }) {
    final today = dayOf(now);
    final days = range.days;
    final count = range.weekly ? (days / 7).ceil() : days;
    int indexOf(DateTime date) {
      final back = _daysBack(today, dayOf(date));
      if (back < 0 || back >= days) return -1;
      return count - 1 - (range.weekly ? back ~/ 7 : back);
    }

    final aired = List.filled(count, 0);
    final downloaded = List.filled(count, 0);
    final missing = List.filled(count, 0);
    final imports = List.filled(count, 0);
    final bytes = List.filled(count, 0);
    var sized = false;
    for (final event in events ?? const <CalendarEvent>[]) {
      if (event.date.isAfter(now)) continue;
      final index = indexOf(event.date);
      if (index < 0) continue;
      aired[index]++;
      switch (calendarStatusOf(event, now)) {
        case CalendarStatus.downloaded:
          downloaded[index]++;
        case CalendarStatus.missing:
          missing[index]++;
        case CalendarStatus.downloading ||
            CalendarStatus.unmonitored ||
            CalendarStatus.onAir ||
            CalendarStatus.unaired:
      }
    }
    for (final event in history ?? const <HistoryEvent>[]) {
      if (event.eventType != HistoryEventType.imported) continue;
      final index = indexOf(event.date);
      if (index < 0) continue;
      imports[index]++;
      if (event.fileSize case final size?) {
        bytes[index] += size;
        sized = true;
      }
    }
    return ActivityStats._(
      range: range,
      sized: sized,
      buckets: [
        for (var i = 0; i < count; i++)
          () {
            final newest = count - 1 - i;
            final end = range.weekly
                ? addDays(today, -7 * newest)
                : addDays(today, -newest);
            final span = range.weekly ? (days - 7 * newest).clamp(1, 7) : 1;
            return ActivityBucket(
              start: addDays(end, -(span - 1)),
              days: span,
              aired: aired[i],
              downloaded: downloaded[i],
              missing: missing[i],
              imports: imports[i],
              bytes: bytes[i],
            );
          }(),
      ],
    );
  }

  final ActivityRange range;
  final List<ActivityBucket> buckets;
  final bool sized;

  int _sum(int Function(ActivityBucket bucket) of) =>
      buckets.fold(0, (sum, bucket) => sum + of(bucket));

  int get aired => _sum((b) => b.aired);
  int get downloaded => _sum((b) => b.downloaded);
  int get missing => _sum((b) => b.missing);
  int get imports => _sum((b) => b.imports);
  int get bytes => _sum((b) => b.bytes);

  int get percentDownloaded => percentOf(downloaded, aired);

  int get busiestAired =>
      buckets.fold(0, (most, b) => b.aired > most ? b.aired : most);

  int get biggestBytes =>
      buckets.fold(0, (most, b) => b.bytes > most ? b.bytes : most);

  int get biggestImports =>
      buckets.fold(0, (most, b) => b.imports > most ? b.imports : most);
}

DateTime activityWindowStart(DateTime today) =>
    addDays(today, -(activityWindowDays - 1));
