import 'package:core/core.dart';

import '../json_reading.dart';
import '../servarr_refs.dart';
import 'quality_record.dart';

HistoryEvent historyEvent(
  JsonObject record,
  ServarrRefs refs, {
  QueueEpisode? Function(JsonObject record)? episode,
}) => HistoryEvent(
  id: requireInt(record, 'id'),
  eventType: _eventType(record['eventType']),
  date: DateTime.parse(requireString(record, 'date')).toUtc(),
  itemRef: refs.item,
  downloadId: optionalString(record, 'downloadId'),
  episode: episode?.call(record),
  sourceTitle: optionalString(record, 'sourceTitle') ?? '',
  details: _details(record['data']),
  seriesTitle: embeddedSubject(record),
  quality: recordQuality(record['quality']),
  languages: recordNames(record['languages'], skip: 'Unknown'),
  customFormats: recordNames(record['customFormats']),
  customFormatScore: switch (record['customFormatScore']) {
    final int score => score,
    _ => null,
  },
);

String? embeddedSubject(JsonObject record, {bool artistAlone = false}) {
  String? title(Object? parent, String field) =>
      parent is JsonObject ? optionalString(parent, field) : null;
  final artist = title(record['artist'], 'artistName');
  final album = title(record['album'], 'title');
  return title(record['series'], 'title') ??
      title(record['movie'], 'title') ??
      switch ((artist, album)) {
        (final artist?, final album?) => '$artist - $album',
        (final artist?, null) => artistAlone ? artist : null,
        _ => album,
      };
}

List<String> recordNames(Object? json, {String? skip}) => switch (json) {
  final List<Object?> entries => [
    for (final entry in entries)
      if (entry is JsonObject)
        if (optionalString(entry, 'name') case final name?)
          if (name != skip) name,
  ],
  _ => const [],
};

HistoryEventType _eventType(Object? word) => switch (word) {
  'grabbed' => HistoryEventType.grabbed,
  'downloadFolderImported' ||
  'movieFolderImported' ||
  'seriesFolderImported' ||
  'trackFileImported' ||
  'bookFileImported' => HistoryEventType.imported,
  'downloadFailed' => HistoryEventType.failed,
  'movieFileRenamed' ||
  'episodeFileRenamed' ||
  'trackFileRenamed' ||
  'bookFileRenamed' => HistoryEventType.renamed,
  'movieFileDeleted' ||
  'episodeFileDeleted' ||
  'trackFileDeleted' ||
  'bookFileDeleted' => HistoryEventType.deleted,
  'downloadIgnored' => HistoryEventType.ignored,
  'trackFileRetagged' => HistoryEventType.retagged,
  'downloadImported' => HistoryEventType.downloadImported,
  'albumImportIncomplete' => HistoryEventType.importIncomplete,
  _ => HistoryEventType.other,
};

Map<String, String> _details(Object? data) => {
  if (data is JsonObject)
    for (final MapEntry(:key, :value) in data.entries)
      if (value is String && !_isSecretName(key) && !_holdsSecret(value))
        key: value,
};

final _secretName = RegExp(
  'url|guid|magnet|key|token|passw|passphrase|secret|cookie|credential|'
  'authorization|session|headers|torrentpass|'
  r'^(auth|pass|pwd|sid|sig|signature)$',
);

bool _isSecretName(String name) =>
    _secretName.hasMatch(name.toLowerCase().replaceAll(RegExp('[-_]'), ''));

final _address = RegExp('://|%3a%2f%2f|magnet:', caseSensitive: false);

final _redactor = SecretRedactor();

bool _holdsSecret(String value) =>
    _address.hasMatch(value) || _redactor.redact(value) != value;
