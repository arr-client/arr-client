library;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import 'app_names.dart';
import 'indexer_records.dart';

enum IndexerEventKind {
  grabbed('releaseGrabbed', 1),
  query('indexerQuery', 2),
  rss('indexerRss', 3),
  auth('indexerAuth', 4),
  info('indexerInfo', 5),
  unknown('unknown', 0);

  const IndexerEventKind(this.wire, this.code);

  final String wire;

  final int code;

  static const filterable = [grabbed, query, rss, auth, info];

  static IndexerEventKind of(String? wire) => values.firstWhere(
    (kind) => kind != unknown && kind.wire == wire,
    orElse: () => unknown,
  );
}

@immutable
final class IndexerEvent {
  const IndexerEvent({
    required this.id,
    required this.kind,
    required this.rawKind,
    required this.date,
    required this.successful,
    this.indexerId,
    this.query,
    this.title,
    this.results,
    this.client,
    this.app,
    this.queryType,
    this.elapsedMs,
  });

  final int id;

  final IndexerEventKind kind;

  final String rawKind;

  final DateTime date;

  final bool successful;

  final int? indexerId;

  final String? query;

  final String? title;

  final int? results;

  final String? client;

  final String? app;

  final String? queryType;

  final int? elapsedMs;

  bool get slow => elapsedMs != null && elapsedMs! >= slowResponseMs;
}

int? wholeMilliseconds(Object? value) => switch (value) {
  final int ms when ms >= 0 => ms,
  final String text when _digits.hasMatch(text.trim()) => int.tryParse(
    text.trim(),
  ),
  _ => null,
};

final _digits = RegExp(r'^\d+$');

@immutable
final class IndexerHistoryFilter {
  const IndexerHistoryFilter({
    this.kind,
    this.indexerIds = const {},
    this.failedOnly = false,
  });

  final IndexerEventKind? kind;

  final Set<int> indexerIds;

  final bool failedOnly;

  int get count => (indexerIds.isEmpty ? 0 : 1) + (failedOnly ? 1 : 0);

  bool get isEmpty => kind == null && count == 0;

  IndexerHistoryFilter copyWith({
    IndexerEventKind? kind,
    bool clearKind = false,
    Set<int>? indexerIds,
    bool? failedOnly,
  }) => IndexerHistoryFilter(
    kind: clearKind ? null : kind ?? this.kind,
    indexerIds: indexerIds ?? this.indexerIds,
    failedOnly: failedOnly ?? this.failedOnly,
  );

  @override
  bool operator ==(Object other) =>
      other is IndexerHistoryFilter &&
      other.kind == kind &&
      other.failedOnly == failedOnly &&
      setEquals(other.indexerIds, indexerIds);

  @override
  int get hashCode =>
      Object.hash(kind, failedOnly, Object.hashAllUnordered(indexerIds));
}

ResultPage<IndexerEvent> historyPage(Object? json, {required int page}) {
  if (json is! JsonObject) throw const FormatException('Not an object');
  final size = json['pageSize'];
  final total = json['totalRecords'];
  if (size is! int || size <= 0 || total is! int) {
    throw const FormatException('A page is missing');
  }
  return ResultPage(
    items: [for (final record in objects(json['records'])) _event(record)],
    page: page,
    hasMore: page * size < total,
    total: total,
  );
}

IndexerEvent _event(JsonObject record) {
  final id = record['id'];
  final date = record['date'];
  final moment = date is String ? DateTime.tryParse(date) : null;
  if (id is! int || moment == null) {
    throw const FormatException('An event is incomplete');
  }
  final raw = record['eventType'];
  final data = record['data'];
  String? text(String field) => data is JsonObject && data[field] is String
      ? data[field] as String
      : null;
  final indexerId = record['indexerId'];
  return IndexerEvent(
    id: id,
    kind: IndexerEventKind.of(raw is String ? raw : null),
    rawKind: raw is String ? raw : '',
    date: moment,
    successful: record['successful'] == true,
    indexerId: indexerId is int && indexerId > 0 ? indexerId : null,
    query: text('query'),
    title: text('grabTitle'),
    results: int.tryParse(text('queryResults') ?? ''),
    client: text('downloadClientName') ?? text('downloadClient'),
    app: indexerAppName(text('source')),
    queryType: _queryType(text('queryType')),
    elapsedMs: data is JsonObject
        ? wholeMilliseconds(data['elapsedTime'])
        : null,
  );
}

String? _queryType(String? type) => switch (type?.trim().toLowerCase()) {
  'search' => 'search',
  'tv-search' || 'tvsearch' => 'tv',
  'movie' || 'movie-search' || 'moviesearch' => 'movie',
  'music' || 'music-search' || 'audio' => 'music',
  'book' || 'book-search' => 'book',
  _ => null,
};
