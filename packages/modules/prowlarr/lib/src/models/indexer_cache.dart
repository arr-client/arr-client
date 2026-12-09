library;

import 'dart:convert';

import 'package:core/core.dart';

const indexersDocument = 'prowlarr.indexers';

String encodeIndexers(List<Indexer> indexers) => jsonEncode([
  for (final indexer in indexers)
    {
      'id': indexer.id,
      'name': indexer.name,
      'protocol': indexer.protocol.name,
      'enabled': indexer.enabled,
      'until': indexer.failureUntil?.toUtc().toIso8601String(),
      'last': indexer.lastFailure?.toUtc().toIso8601String(),
      'failuresRead': indexer.failuresRead,
      'pages': indexer.supportsPagination,
      'privacy': indexer.privacy.name,
      'priority': indexer.priority,
      'content': [for (final content in indexer.content) content.name],
    },
]);

List<Indexer>? decodeIndexers(String body) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is! List<Object?>) return null;
    return [
      for (final record in decoded)
        if (record is! Map<String, Object?>)
          throw const FormatException('Not an object')
        else
          _indexer(record),
    ];
  } on FormatException {
    return null;
  } on TypeError {
    return null;
  }
}

Indexer _indexer(Map<String, Object?> record) => Indexer(
  id: record['id']! as int,
  name: record['name']! as String,
  protocol:
      DownloadProtocol.values.asNameMap()[record['protocol']] ??
      DownloadProtocol.unknown,
  enabled: record['enabled'] == true,
  failureUntil: _time(record['until']),
  lastFailure: _time(record['last']),
  failuresRead: record['failuresRead'] != false,
  supportsPagination: record['pages'] == true,
  privacy:
      IndexerPrivacy.values.asNameMap()[record['privacy']] ??
      IndexerPrivacy.unknown,
  priority: record['priority'] as int?,
  content: {
    for (final name in record['content']! as List<Object?>)
      ?IndexerContent.values.asNameMap()[name],
  },
);

DateTime? _time(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;
