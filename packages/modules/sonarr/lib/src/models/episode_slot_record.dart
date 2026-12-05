import 'package:core/core.dart';

import 'json_fields.dart';
import 'series_record.dart';

EpisodeSlot readEpisodeSlot(JsonObject record, {required QueueEffect queue}) {
  final series = switch (record['series']) {
    final JsonObject series => series,
    _ => null,
  };
  final runtime =
      optionalPositive(record, 'runtime') ??
      (series == null ? null : optionalPositive(series, 'runtime')) ??
      0;
  final tags = series?['tags'];
  return EpisodeSlot(
    hasFile: record['hasFile'] == true,
    downloading: queue != QueueEffect.none || record['grabbed'] == true,
    monitored: record['monitored'] == true && series?['monitored'] != false,
    runtime: Duration(minutes: runtime),
    markers: calendarMarkers(record),
    tagIds: {if (tags is List<Object?>) ...tags.whereType<int>()},
    seriesId: optionalPositive(record, 'seriesId'),
    daily:
        series != null &&
        readSeriesType(series['seriesType']) == SeriesType.daily,
  );
}

Set<CalendarMarker> calendarMarkers(JsonObject record) {
  final season = record['seasonNumber'];
  final number = record['episodeNumber'];
  final series = record['series'];
  final anime =
      series is JsonObject &&
      readSeriesType(series['seriesType']) == SeriesType.anime;
  final missingAbsolute =
      anime &&
      season is int &&
      season > 0 &&
      optionalPositive(record, 'absoluteEpisodeNumber') == null;
  final file = record['episodeFile'];
  return {
    if (number == 1 && season is int && season > 0)
      season == 1
          ? CalendarMarker.seriesPremiere
          : CalendarMarker.seasonPremiere,
    ?switch (record['finaleType']) {
      'series' => CalendarMarker.seriesFinale,
      'season' => CalendarMarker.seasonFinale,
      'midseason' => CalendarMarker.midseasonFinale,
      _ => null,
    },
    if (number == 0 || season == 0) CalendarMarker.special,
    if (file is JsonObject && file['qualityCutoffNotMet'] == true)
      CalendarMarker.cutoffNotMet,
    if (missingAbsolute) CalendarMarker.missingAbsoluteNumber,
    if (record['unverifiedSceneNumbering'] == true && !missingAbsolute)
      CalendarMarker.sceneNumberingNotVerified,
  };
}
