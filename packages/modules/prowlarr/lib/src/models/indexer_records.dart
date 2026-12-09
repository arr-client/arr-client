library;

import 'package:core/core.dart';

List<JsonObject> objects(Object? json) => [
  for (final entry in _list(json)) _object(entry),
];

List<Object?> _list(Object? json) =>
    json is List<Object?> ? json : throw const FormatException('Not a list');

JsonObject _object(Object? json) =>
    json is JsonObject ? json : throw const FormatException('Not an object');

int _requireInt(JsonObject record, String field) => switch (record[field]) {
  final int value => value,
  _ => throw const FormatException('A number is missing'),
};

String _requireString(JsonObject record, String field) =>
    switch (record[field]) {
      final String value => value,
      _ => throw const FormatException('A text is missing'),
    };

DateTime? _time(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

typedef IndexerFailure = ({DateTime? until, DateTime? last});

Map<int, IndexerFailure> indexerFailures(Object? json) => {
  for (final record in _list(json))
    if (record is JsonObject && record['indexerId'] is int)
      record['indexerId']! as int: (
        until: _time(record['disabledTill']),
        last: _time(record['mostRecentFailure']),
      ),
};

List<Indexer> indexerRecords(
  Object? json,
  Map<int, IndexerFailure> failures, {
  bool failuresRead = true,
}) => [
  for (final record in objects(json))
    _indexer(
      record,
      failures[_requireInt(record, 'id')],
      failuresRead: failuresRead,
    ),
];

Indexer _indexer(
  JsonObject record,
  IndexerFailure? failure, {
  required bool failuresRead,
}) => Indexer(
  id: _requireInt(record, 'id'),
  name: _requireString(record, 'name'),
  protocol:
      DownloadProtocol.values.asNameMap()[record['protocol']] ??
      DownloadProtocol.unknown,
  enabled: record['enable'] == true,
  failureUntil: failure?.until,
  lastFailure: failure?.last,
  failuresRead: failuresRead,
  supportsPagination: record['supportsPagination'] == true,
);

List<IndexerCategory> categoryRecords(Object? json) => [
  for (final record in objects(json)) ...[
    _category(record),
    if (record['subCategories'] case final List<Object?> subcategories)
      for (final subcategory in objects(subcategories)) _category(subcategory),
  ],
];

IndexerCategory _category(JsonObject record) => IndexerCategory(
  id: _requireInt(record, 'id'),
  name: _requireString(record, 'name'),
);
