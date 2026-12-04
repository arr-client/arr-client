import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import 'json_fields.dart';
import 'media_record.dart';

/// The state of a series (data-model.md LibraryItem.state).
///
/// What it wants is what the server counts in `episodeCount`: the aired
/// episodes that are monitored, plus any with a file. So a count of 0 does not
/// say that nothing has aired; `totalEpisodeCount` counts every episode, aired
/// or not, and is no better. With nothing wanted:
///
/// - a monitored episode still to air (`nextAiring`, which the server gives
///   for monitored episodes only) is waited for: unreleased;
/// - otherwise, if episodes have aired ([_hasAired]), they are all unmonitored,
///   and the series reads as unmonitored, whatever its flag: nothing is missing
///   and nothing is waited for;
/// - otherwise nothing has aired yet: unreleased, or unmonitored if the flag of
///   the series is off.
///
/// Files come first, as for any item: a series with some is partial or
/// downloaded whatever else is true.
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

/// Whether any episode of the series has aired, though none may be monitored.
///
/// The statistics hold no count of aired episodes that are not monitored, so
/// this goes by what the server says of the series: a `previousAiring` (which
/// Sonarr leaves out when no aired episode is monitored, so it proves only so
/// much), or a status of ended or continuing, which Sonarr gives only once the
/// first episode has aired (`upcoming` is the one before that). Either needs
/// episodes to exist: a series just added has none until it is refreshed.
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

/// A record of `GET series`.
Series readSeries(JsonObject record, ItemRef ref, ItemState state) {
  final title = requireText(record, 'title');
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
    sizeOnDisk: optionalNumber(_statistics(record), 'sizeOnDisk')?.toInt() ?? 0,
    addedAt: DateTime.tryParse(optionalText(record, 'added') ?? '')?.toUtc(),
    network: optionalText(record, 'network'),
    runtime: switch (optionalPositive(record, 'runtime')) {
      final minutes? => Duration(minutes: minutes),
      null => null,
    },
    certification: optionalText(record, 'certification'),
    seriesType: readSeriesType(record['seriesType']),
    seasonFolder: record['seasonFolder'] == true,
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
  );
}

JsonObject _statistics(JsonObject record) => switch (record['statistics']) {
  final JsonObject statistics => statistics,
  _ => const {},
};

/// Sonarr gives one score and does not say whose it is.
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
  );
}

/// The type a series names by [word], `standard`, `daily` or `anime`.
SeriesType readSeriesType(Object? word) =>
    SeriesType.values.asNameMap()[word] ?? SeriesType.unknown;
