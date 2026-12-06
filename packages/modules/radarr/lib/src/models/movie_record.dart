import 'package:core/core.dart';

import 'image_record.dart';
import 'json_fields.dart';
import 'media_file_record.dart';

bool movieReleased(Object? available) => available != false;

ItemState movieState(JsonObject record, {required QueueEffect queue}) {
  final hasFile = record['hasFile'] == true;
  return ItemState.resolve(
    downloading: queue == QueueEffect.downloading,
    needsAttention: queue == QueueEffect.needsAttention,
    allWantedPresent: hasFile,
    anyPresent: hasFile,
    monitored: record['monitored'] == true,
    released: movieReleased(record['isAvailable']),
  );
}

Movie readMovie(
  JsonObject record, {
  required String instanceId,
  required ItemState state,
}) {
  final title = requireText(record, 'title');
  return Movie(
    ref: ItemRef(
      instanceId: instanceId,
      kind: MediaKind.movie,
      remoteId: requireInt(record, 'id'),
    ),
    title: title,
    sortTitle: optionalText(record, 'sortTitle') ?? title,
    monitored: record['monitored'] == true,
    state: state,
    year: _positive(record['year']),
    overview: optionalText(record, 'overview'),
    images: readImages(record),
    qualityProfileId: _positive(record['qualityProfileId']),
    tagIds: switch (record['tags']) {
      final List<Object?> tags => tags.whereType<int>().toSet(),
      _ => const {},
    },
    path: optionalText(record, 'path'),
    sizeOnDisk: _positive(record['sizeOnDisk']) ?? 0,
    addedAt: _date(record, 'added'),
    runtime: switch (_positive(record['runtime'])) {
      final minutes? => Duration(minutes: minutes),
      null => null,
    },
    genres: switch (record['genres']) {
      final List<Object?> genres => genres.whereType<String>().toList(),
      _ => const [],
    },
    certification: optionalText(record, 'certification'),
    ratings: _ratings(record['ratings']),
    studio: optionalText(record, 'studio'),
    inCinemas: _date(record, 'inCinemas'),
    digitalRelease: _date(record, 'digitalRelease'),
    physicalRelease: _date(record, 'physicalRelease'),
    lastSearchTime: _date(record, 'lastSearchTime'),
    minimumAvailability:
        MinimumAvailability.values.asNameMap()[record['minimumAvailability']] ??
        MinimumAvailability.unknown,
    hasFile: record['hasFile'] == true,
    available: switch (record['isAvailable']) {
      final bool available => available,
      _ => null,
    },
    file: switch (record['movieFile']) {
      final JsonObject file => readMediaFile(file),
      _ => null,
    },
    status:
        MovieStatus.values.asNameMap()[record['status']] ?? MovieStatus.unknown,
    originalLanguage: switch (record['originalLanguage']) {
      final JsonObject language => optionalText(language, 'name'),
      _ => null,
    },
    collection: switch (record['collection']) {
      final JsonObject collection => optionalText(collection, 'title'),
      _ => null,
    },
    ids: MovieIds(
      tmdb: _positive(record['tmdbId']),
      imdb: MovieIds.imdbOf(record['imdbId']),
      trailer: MovieIds.trailerOf(record['youTubeTrailerId']),
    ),
    alternateTitles: [
      for (final entry in objectsIn(record, 'alternateTitles'))
        if (optionalText(entry, 'title') case final title?)
          AlternateTitle(title: title),
    ],
  );
}

AddCandidate readCandidate(JsonObject record, {required String instanceId}) =>
    AddCandidate(
      kind: MediaKind.movie,
      title: requireText(record, 'title'),
      externalIds: ExternalIds(
        tmdbId: _positive(record['tmdbId']),
        imdbId: optionalText(record, 'imdbId'),
      ),
      year: _positive(record['year']),
      overview: optionalText(record, 'overview'),
      images: readImages(record),
      existingRefs: [
        if (libraryId(record) case final id?)
          ItemRef(instanceId: instanceId, kind: MediaKind.movie, remoteId: id),
      ],
      sourceByInstance: {instanceId: record},
    );

int? libraryId(JsonObject record) => _positive(record['id']);

int? _positive(Object? value) => value is int && value > 0 ? value : null;

DateTime? _date(JsonObject record, String field) =>
    DateTime.tryParse(optionalText(record, field) ?? '')?.toUtc();

List<Rating> _ratings(Object? json) => [
  if (json is JsonObject)
    for (final MapEntry(key: source, value: rating) in json.entries)
      if (rating case {'value': final num value})
        Rating(
          source: source,
          value: value.toDouble(),
          votes: switch (rating) {
            {'votes': final int votes} => votes,
            _ => null,
          },
        ),
];
