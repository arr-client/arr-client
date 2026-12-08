import 'package:core/core.dart';

import '../json_reading.dart';
import '../servarr_refs.dart';
import 'quality_record.dart';

HistoryEvent historyEvent(
  JsonObject record,
  ServarrRefs refs, {
  QueueEpisode? Function(JsonObject record)? episode,
  List<MediaImage> Function(JsonObject record)? images,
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
  images: images?.call(record) ?? const [],
);

String? embeddedSubject(JsonObject record, {bool creatorAlone = false}) {
  String? title(Object? parent, String field) =>
      parent is JsonObject ? optionalString(parent, field) : null;
  final creator =
      title(record['artist'], 'artistName') ??
      title(record['author'], 'authorName');
  final work =
      title(record['album'], 'title') ?? title(record['book'], 'title');
  return title(record['series'], 'title') ??
      title(record['movie'], 'title') ??
      switch ((creator, work)) {
        (final creator?, final work?) => '$creator - $work',
        (final creator?, null) => creatorAlone ? creator : null,
        _ => work,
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
  'trackFileRetagged' || 'bookFileRetagged' => HistoryEventType.retagged,
  'downloadImported' => HistoryEventType.downloadImported,
  'albumImportIncomplete' ||
  'bookImportIncomplete' => HistoryEventType.importIncomplete,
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
