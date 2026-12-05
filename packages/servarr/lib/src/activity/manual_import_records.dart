library;

import 'package:core/core.dart';

import '../json_reading.dart';
import '../records/quality_record.dart';
import 'servarr_import_mapping.dart';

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

Quality definedQuality(JsonObject record) =>
    recordQuality(record) ??
    (throw const FormatException('A quality is missing'));

Language readLanguage(JsonObject record) =>
    Language(id: requireInt(record, 'id'), name: requireString(record, 'name'));

MapEntry<int, JsonObject> qualityById(JsonObject record) =>
    MapEntry(definedQuality(record).id, asObject(record['quality']));

int? correctedQualityId(ManualImportCandidate candidate) {
  final chosen = candidate.quality?.id;
  return chosen == recordQuality(candidate.rawJson['quality'])?.id
      ? null
      : chosen;
}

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

int? _bookId(JsonObject record) => switch (record['book']) {
  {'id': final int id} when id > 0 => id,
  _ => null,
};

int? _albumId(JsonObject record) => switch (record['album']) {
  {'id': final int id} when id > 0 => id,
  _ => null,
};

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
