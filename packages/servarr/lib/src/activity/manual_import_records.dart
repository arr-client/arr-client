/// The records of manual import: what the server says of a file, what can be
/// chosen for it and what is sent back.
library;

import 'package:core/core.dart';

import '../json_reading.dart';
import '../records/quality_record.dart';
import 'servarr_import_mapping.dart';

/// A record of `GET manualimport`.
ManualImportCandidate importCandidate(
  JsonObject record,
  ServarrImportMapping mapping,
) {
  final match = mapping.match(record);
  return ManualImportCandidate(
    path: requireString(record, 'path'),
    size: optionalNumber(record, 'size')?.toInt() ?? 0,
    downloadId: optionalString(record, 'downloadId'),
    matchedRef: match.item,
    episodeIds: match.episodeIds,
    images: match.images,
    albumId: _albumId(record),
    albumReleaseId: _albumReleaseId(record),
    bookId: _bookId(record),
    trackIds: _trackIds(record),
    quality: recordQuality(record['quality']),
    languages: _languages(record['languages']),
    rejections: _rejections(record['rejections']),
    rawJson: record,
  );
}

/// [sent] as [record], of the answer to `POST manualimport`, now has it.
///
/// The answer has no size and no folder name, so those stay.
ManualImportCandidate reprocessedCandidate(
  ManualImportCandidate sent,
  JsonObject record,
  ServarrImportMapping mapping,
) {
  final match = mapping.match(record);
  return ManualImportCandidate(
    path: sent.path,
    size: sent.size,
    downloadId: sent.downloadId,
    selected: sent.selected,
    matchedRef: match.item,
    episodeIds: match.episodeIds,
    images: match.images.isEmpty ? sent.images : match.images,
    albumId: _albumId(record),
    albumReleaseId: _albumReleaseId(record),
    bookId: _bookId(record),
    trackIds: _trackIds(record),
    quality: recordQuality(record['quality']),
    languages: _languages(record['languages']),
    rejections: _rejections(record['rejections']),
    rawJson: {...sent.rawJson, ...record},
  );
}

/// A record of `GET qualitydefinition`.
Quality definedQuality(JsonObject record) =>
    recordQuality(record) ??
    (throw const FormatException('A quality is missing'));

/// A record of `GET language`.
Language readLanguage(JsonObject record) =>
    Language(id: requireInt(record, 'id'), name: requireString(record, 'name'));

/// A record of `GET qualitydefinition` as the id of its quality and the whole
/// `quality` object, which a write has to send.
MapEntry<int, JsonObject> qualityById(JsonObject record) =>
    MapEntry(definedQuality(record).id, asObject(record['quality']));

/// The id of the quality chosen for [candidate], if it is not the record's.
int? correctedQualityId(ManualImportCandidate candidate) {
  final chosen = candidate.quality?.id;
  return chosen == recordQuality(candidate.rawJson['quality'])?.id
      ? null
      : chosen;
}

/// What both `POST manualimport` and the import command say of [candidate]:
/// its corrections, and of the server's record only what the import needs.
///
/// [qualities] must have the [correctedQualityId] of the candidate.
/// [withLanguages] is false for a service that has none.
JsonObject importEntry(
  ManualImportCandidate candidate,
  ServarrImportMapping mapping,
  Map<int, JsonObject> qualities, {
  required bool withLanguages,
}) {
  final raw = candidate.rawJson;
  return {
    'path': candidate.path,
    'downloadId': ?candidate.downloadId,
    'quality': ?_sentQuality(candidate, qualities),
    if (withLanguages)
      'languages': [
        for (final language in candidate.languages)
          {'id': language.id, 'name': language.name},
      ],
    for (final field in const ['releaseGroup', 'indexerFlags', 'releaseType'])
      if (raw.containsKey(field)) field: raw[field],
    ...mapping.ids(candidate),
  };
}

/// The record's quality as it is, unless the user chose another: then that one
/// as the server defines it, with the record's revision. The server takes the
/// source and resolution from what is sent, not from the id.
Object? _sentQuality(
  ManualImportCandidate candidate,
  Map<int, JsonObject> qualities,
) {
  final recorded = candidate.rawJson['quality'];
  final corrected = correctedQualityId(candidate);
  if (corrected == null) return recorded;
  return {
    'quality': qualities[corrected],
    if (recorded case {'revision': final Object revision}) 'revision': revision,
  };
}

// Only records of books have one.
int? _bookId(JsonObject record) => switch (record['book']) {
  {'id': final int id} when id > 0 => id,
  _ => null,
};

// Only records of music have an album and tracks.
int? _albumId(JsonObject record) => switch (record['album']) {
  {'id': final int id} when id > 0 => id,
  _ => null,
};

// 0 where the server has chosen none.
int? _albumReleaseId(JsonObject record) => switch (record['albumReleaseId']) {
  final int id when id > 0 && _albumId(record) != null => id,
  _ => null,
};

List<int> _trackIds(JsonObject record) => [
  if (record['tracks'] case final List<Object?> tracks)
    for (final track in tracks)
      if (track case {'id': final int id} when id > 0) id,
];

List<Language> _languages(Object? json) => [
  if (json is List<Object?>)
    for (final entry in json)
      if (entry case {'id': final int id, 'name': final String name})
        Language(id: id, name: name),
];

List<String> _rejections(Object? json) => [
  if (json is List<Object?>)
    for (final entry in json)
      if (entry case {'reason': final String reason}) reason,
];
