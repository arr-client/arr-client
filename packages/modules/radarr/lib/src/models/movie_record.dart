import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import 'image_record.dart';
import 'json_fields.dart';
import 'media_file_record.dart';

/// The state of the movie in [record]. What the queue does to it is not part
/// of the record.
ItemState movieState(JsonObject record, {required QueueEffect queue}) {
  final hasFile = record['hasFile'] == true;
  return ItemState.resolve(
    downloading: queue == QueueEffect.downloading,
    needsAttention: queue == QueueEffect.needsAttention,
    allWantedPresent: hasFile,
    anyPresent: hasFile,
    monitored: record['monitored'] == true,
    // The server counts its availability delay in, so the dates are not used.
    released: record['isAvailable'] != false,
  );
}

/// A record of `GET movie`.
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
    minimumAvailability:
        MinimumAvailability.values.asNameMap()[record['minimumAvailability']] ??
        MinimumAvailability.unknown,
    file: switch (record['movieFile']) {
      final JsonObject file => readMediaFile(file),
      _ => null,
    },
  );
}

/// A result of `GET movie/lookup`. The record is kept as received, to be
/// posted back to the instance that gave it.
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

/// The id of the movie in the library. A lookup result outside it has none.
int? libraryId(JsonObject record) => _positive(record['id']);

/// Radarr writes zero for a number it does not know.
int? _positive(Object? value) => value is int && value > 0 ? value : null;

DateTime? _date(JsonObject record, String field) =>
    DateTime.tryParse(optionalText(record, field) ?? '')?.toUtc();

/// `ratings` holds one object for each source.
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
