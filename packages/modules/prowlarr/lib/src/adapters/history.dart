import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../models/history_records.dart';

const historyPageSize = 50;

final class ProwlarrHistory {
  ProwlarrHistory(this._client);

  final ServarrClient _client;

  ServiceResult<ResultPage<IndexerEvent>> page(
    IndexerHistoryFilter filter, {
    int page = 1,
  }) => _client.read(
    'history',
    (json) => historyPage(json, page: page),
    query: {
      'page': ['$page'],
      'pageSize': ['$historyPageSize'],
      'sortKey': ['date'],
      'sortDirection': ['descending'],
      if (filter.kind case final kind? when kind != IndexerEventKind.unknown)
        'eventType': ['${kind.code}'],
      if (filter.failedOnly) 'successful': ['false'],
      if (filter.indexerIds.isNotEmpty)
        'indexerIds': [for (final id in filter.indexerIds) '$id'],
    },
  );
}
