import 'package:core/core.dart';

import 'json_fields.dart';
import 'media_record.dart';

ItemState seriesState(JsonObject record, {required QueueEffect queue}) {
  final statistics = _statistics(record);
  final wanted = optionalNumber(statistics, 'episodeCount') ?? 0;
  final present = optionalNumber(statistics, 'episodeFileCount') ?? 0;
  final waiting =
      optionalText(record, 'nextAiring') != null ||
      optionalText(statistics, 'nextAiring') != null;
  final released =
      wanted > 0 || present > 0 || (!waiting && _hasAired(record, statistics));
  return ItemState.resolve(
    downloading: queue == QueueEffect.downloading,
    needsAttention: queue == QueueEffect.needsAttention,
    allWantedPresent: wanted > 0 && present >= wanted,
    anyPresent: present > 0,
    monitored: record['monitored'] == true && (wanted > 0 || !released),
    released: released,
  );
}

bool _hasAired(JsonObject record, JsonObject statistics) {
  final total = optionalNumber(statistics, 'totalEpisodeCount') ?? 0;
  if (total <= 0) return false;
  if (optionalText(record, 'previousAiring') != null ||
      optionalText(statistics, 'previousAiring') != null) {
    return true;
  }
  return switch (record['status']) {
    'ended' || 'continuing' => true,
    _ => false,
  };
}

Series readSeries(JsonObject record, ItemRef ref, ItemState state) {
  final title = requireText(record, 'title');
  final statistics = _statistics(record);
  return Series(
    ref: ref,
    title: title,
    sortTitle: optionalText(record, 'sortTitle') ?? title,
    monitored: record['monitored'] == true,
    state: state,
    year: optionalPositive(record, 'year'),
    overview: optionalText(record, 'overview'),
    images: readImages(record['images']),
    qualityProfileId: optionalPositive(record, 'qualityProfileId'),
    tagIds: {
      if (record['tags'] case final List<Object?> tags)
        ...tags.whereType<int>(),
    },
    path: optionalText(record, 'path'),
    sizeOnDisk: optionalNumber(statistics, 'sizeOnDisk')?.toInt() ?? 0,
    episodeFileCount:
        optionalNumber(statistics, 'episodeFileCount')?.toInt() ?? 0,
    addedAt: DateTime.tryParse(optionalText(record, 'added') ?? '')?.toUtc(),
    network: optionalText(record, 'network'),
    runtime: switch (optionalPositive(record, 'runtime')) {
      final minutes? => Duration(minutes: minutes),
      null => null,
    },
    certification: optionalText(record, 'certification'),
    seriesType: readSeriesType(record['seriesType']),
    seasonFolder: record['seasonFolder'] == true,
    monitorNewItems: MonitorNewItems.fromWire(record['monitorNewItems']),
    status:
        SeriesStatus.values.asNameMap()[record['status']] ??
        SeriesStatus.unknown,
    genres: [
      if (record['genres'] case final List<Object?> genres)
        ...genres.whereType<String>(),
    ],
    ratings: _ratings(record['ratings']),
    seasons: [
      if (record['seasons'] case final List<Object?> seasons)
        for (final season in seasons) _season(asObject(season)),
    ],
    firstAired: _date(record, 'firstAired'),
    lastAired: _date(record, 'lastAired'),
    nextAiring: _date(record, 'nextAiring') ?? _date(statistics, 'nextAiring'),
    previousAiring:
        _date(record, 'previousAiring') ?? _date(statistics, 'previousAiring'),
    originalLanguage: switch (record['originalLanguage']) {
      final JsonObject language => optionalText(language, 'name'),
      _ => null,
    },
    ids: SeriesIds(
      tvdb: optionalPositive(record, 'tvdbId'),
      tmdb: optionalPositive(record, 'tmdbId'),
      tvMaze: optionalPositive(record, 'tvMazeId'),
      imdb: SeriesIds.imdbOf(record['imdbId']),
    ),
    alternateTitles: _alternateTitles(record['alternateTitles']),
    seasonCount: optionalNumber(statistics, 'seasonCount')?.toInt(),
    releaseGroups: [
      if (statistics['releaseGroups'] case final List<Object?> groups)
        ...groups.whereType<String>(),
    ],
    episodeCount: optionalNumber(statistics, 'episodeCount')?.toInt() ?? 0,
    totalEpisodeCount:
        optionalNumber(statistics, 'totalEpisodeCount')?.toInt() ?? 0,
  );
}

DateTime? _date(JsonObject record, String field) =>
    DateTime.tryParse(optionalText(record, field) ?? '')?.toUtc();

List<AlternateTitle> _alternateTitles(Object? json) => [
  if (json is List<Object?>)
    for (final entry in json)
      if (entry is JsonObject && optionalText(entry, 'title') != null)
        AlternateTitle(
          title: requireText(entry, 'title'),
          seasonNumber: switch (entry['seasonNumber']) {
            final int number when number >= 0 => number,
            _ => null,
          },
          sceneSeasonNumber: switch (entry['sceneSeasonNumber']) {
            final int number when number >= 0 => number,
            _ => null,
          },
          sceneOrigin: optionalText(entry, 'sceneOrigin'),
        ),
];

JsonObject _statistics(JsonObject record) => switch (record['statistics']) {
  final JsonObject statistics => statistics,
  _ => const {},
};

List<Rating> _ratings(Object? json) {
  if (json is! JsonObject) return const [];
  final value = optionalNumber(json, 'value');
  if (value == null || value <= 0) return const [];
  return [
    Rating(
      source: '',
      value: value.toDouble(),
      votes: optionalNumber(json, 'votes')?.toInt(),
    ),
  ];
}

Season _season(JsonObject record) {
  final statistics = _statistics(record);
  int count(String field) => optionalNumber(statistics, field)?.toInt() ?? 0;
  return Season(
    number: requireInt(record, 'seasonNumber'),
    monitored: record['monitored'] == true,
    episodeCount: count('episodeCount'),
    episodeFileCount: count('episodeFileCount'),
    totalEpisodeCount: count('totalEpisodeCount'),
    sizeOnDisk: count('sizeOnDisk'),
    images: readImages(record['images']),
  );
}

SeriesType readSeriesType(Object? word) =>
    SeriesType.values.asNameMap()[word] ?? SeriesType.unknown;
