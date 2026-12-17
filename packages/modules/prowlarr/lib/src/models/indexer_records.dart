library;

import 'package:core/core.dart';

import 'app_names.dart';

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
  privacy: switch (record['privacy']) {
    'public' => IndexerPrivacy.public,
    'semiPrivate' => IndexerPrivacy.semiPrivate,
    'private' => IndexerPrivacy.private,
    _ => IndexerPrivacy.unknown,
  },
  priority: record['priority'] is int ? record['priority']! as int : null,
  content: _content(record['capabilities']),
);

Set<IndexerContent> _content(Object? capabilities) {
  if (capabilities is! JsonObject) return const {};
  final found = <IndexerContent>{};
  void walk(Object? categories) {
    if (categories is! List<Object?>) return;
    for (final category in categories) {
      if (category is! JsonObject) continue;
      if (category['id'] case final int id) {
        switch (id ~/ 1000) {
          case 2:
            found.add(IndexerContent.movies);
          case 3:
            found.add(IndexerContent.audio);
          case 5:
            found.add(IndexerContent.tv);
          case 7:
            found.add(IndexerContent.books);
        }
      }
      walk(category['subCategories']);
    }
  }

  walk(capabilities['categories']);
  return found;
}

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

List<IndexerStat> indexerStatRecords(Object? json) {
  if (json is! JsonObject) throw const FormatException('Not an object');
  final indexers = json['indexers'];
  return [
    if (indexers != null)
      for (final record in objects(indexers))
        IndexerStat(
          id: _requireInt(record, 'indexerId'),
          name: _requireString(record, 'indexerName'),
          queries: _count(record, 'numberOfQueries'),
          grabs: _count(record, 'numberOfGrabs'),
          failedQueries: _count(record, 'numberOfFailedQueries'),
          failedGrabs: _count(record, 'numberOfFailedGrabs'),
          averageResponseMs: _count(record, 'averageResponseTime'),
        ),
  ];
}

IndexerReport indexerReportRecords(Object? json) {
  final indexers = indexerStatRecords(json);
  final agents = (json as JsonObject)['userAgents'];
  return IndexerReport(
    indexers: indexers,
    apps: [
      if (agents is List<Object?>)
        for (final record in agents)
          if (record is JsonObject)
            if (_lenientCount(record['numberOfQueries']) case final queries)
              if (_lenientCount(record['numberOfGrabs']) case final grabs)
                if (queries + grabs > 0)
                  IndexerAppStat(
                    app: indexerAppName(
                      record['userAgent'] is String
                          ? record['userAgent'] as String
                          : null,
                    ),
                    queries: queries,
                    grabs: grabs,
                  ),
    ],
  );
}

int _lenientCount(Object? value) => switch (value) {
  final int count when count > 0 => count,
  final double count when count > 0 && count.isFinite => count.round(),
  _ => 0,
};

int _count(JsonObject record, String field) => switch (record[field]) {
  final int value when value >= 0 => value,
  final double value when value >= 0 && value.isFinite => value.round(),
  null => 0,
  _ => throw const FormatException('A count is not a number'),
};
