import 'package:core/core.dart';

import 'json_fields.dart';
import 'media_record.dart';
import 'series_record.dart';

/// The state of an episode (data-model.md LibraryItem.state) at [now].
ItemState episodeState(
  JsonObject record, {
  required QueueEffect queue,
  required DateTime now,
}) {
  final hasFile = record['hasFile'] == true;
  final aired = _airDate(record);
  return ItemState.resolve(
    downloading: queue == QueueEffect.downloading,
    needsAttention: queue == QueueEffect.needsAttention,
    allWantedPresent: hasFile,
    anyPresent: hasFile,
    monitored: record['monitored'] == true,
    released: aired != null && !aired.isAfter(now),
  );
}

/// What episodes sort by: their place in the series.
String episodeSortTitle(JsonObject record) {
  String part(String field) => '${requireInt(record, field)}'.padLeft(6, '0');
  return '${part('seasonNumber')}x${part('episodeNumber')}';
}

/// A record of `GET episode`.
Episode readEpisode(
  JsonObject record, {
  required ItemRef ref,
  required ItemRef series,
  required String? seriesTitle,
  required ItemState state,
  SeriesType? seriesType,
}) {
  final file = switch (record['episodeFile']) {
    final JsonObject file => readFile(file),
    _ => null,
  };
  return Episode(
    ref: ref,
    title: optionalText(record, 'title') ?? '',
    sortTitle: episodeSortTitle(record),
    monitored: record['monitored'] == true,
    state: state,
    overview: optionalText(record, 'overview'),
    images: [
      ...readImages(record['images']),
      ...embeddedSeriesImages(record['series']),
    ],
    path: file?.path,
    sizeOnDisk: file?.size ?? 0,
    parent: series,
    parentTitle: seriesTitle,
    seasonNumber: requireInt(record, 'seasonNumber'),
    episodeNumber: requireInt(record, 'episodeNumber'),
    airDateUtc: _airDate(record),
    airDay: episodeAirDay(record),
    absoluteEpisodeNumber: optionalPositive(record, 'absoluteEpisodeNumber'),
    // What the caller knows of the series, or else what the record embeds.
    seriesType:
        seriesType ??
        switch (record['series']) {
          final JsonObject series => readSeriesType(series['seriesType']),
          _ => SeriesType.standard,
        },
    hasFile: record['hasFile'] == true,
    file: file,
  );
}

DateTime? _airDate(JsonObject record) =>
    DateTime.tryParse(optionalText(record, 'airDateUtc') ?? '')?.toUtc();

final _day = RegExp(r'^(\d{4})-(\d{2})-(\d{2})');

/// `airDate` of an episode record, the day where the network is. Null where
/// the server gives none.
DateTime? episodeAirDay(JsonObject record) {
  final match = _day.firstMatch(optionalText(record, 'airDate') ?? '');
  if (match == null) return null;
  return DateTime.utc(
    int.parse(match[1]!),
    int.parse(match[2]!),
    int.parse(match[3]!),
  );
}
