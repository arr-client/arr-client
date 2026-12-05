import 'package:core/core.dart';

import '../json_reading.dart';
import '../servarr_refs.dart';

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
);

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
