import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../models/indexer_records.dart';
import '../search_route.dart';

final class ProwlarrIndexerSearchAdapter implements IndexerStatistics {
  ProwlarrIndexerSearchAdapter(this._client, this.instanceId);

  final ServarrClient _client;

  final String instanceId;

  @override
  ServiceResult<List<Indexer>> indexers() async {
    final status = await _client.read('indexerstatus', indexerFailures);
    final failures = switch (status) {
      Ok(:final value) => value,
      Err() => const <int, IndexerFailure>{},
    };
    return _client.read(
      'indexer',
      (json) => indexerRecords(json, failures, failuresRead: status is Ok),
    );
  }

  @override
  ServiceResult<List<IndexerCategory>> categories() =>
      _client.read('indexer/categories', categoryRecords);

  @override
  ServiceResult<List<Release>> search(
    String term, {
    Set<int> categoryIds = const {},
    Set<int> indexerIds = const {},
    IndexerSearchType type = IndexerSearchType.search,
    int? limit,
    int offset = 0,
  }) async {
    if (term.trim().isEmpty || (limit != null && limit < 1) || offset < 0) {
      return const Err(Validation([]));
    }
    return _client.textSearch({
      'query': [term],
      'type': [type.name],
      if (categoryIds.isNotEmpty)
        'categories': [for (final id in categoryIds) '$id'],
      if (indexerIds.isNotEmpty)
        'indexerIds': [for (final id in indexerIds) '$id'],
      if (limit != null) 'limit': ['$limit'],
      if (limit != null && offset > 0) 'offset': ['$offset'],
    });
  }

  @override
  ServiceResult<void> grab(Release release, {int? downloadClientId}) =>
      _client.grab(release, path: 'search', downloadClientId: downloadClientId);

  @override
  ServiceResult<Set<ReleaseKey>> grabMany(List<Release> releases) =>
      _client.grabBulk(releases);

  @override
  ModuleRoute entryRoute() =>
      ModuleRoute(instanceId: instanceId, path: searchPattern);

  @override
  ServiceResult<List<IndexerStat>> indexerStatistics({
    required DateTime from,
    required DateTime to,
  }) async => switch (await indexerReport(from: from, to: to)) {
    Ok(:final value) => Ok(value.indexers),
    Err(:final error) => Err(error),
  };

  @override
  ServiceResult<IndexerReport> indexerReport({
    required DateTime from,
    required DateTime to,
  }) => _client.read(
    'indexerstats',
    indexerReportRecords,
    query: {
      'startDate': [from.toUtc().toIso8601String()],
      'endDate': [to.toUtc().toIso8601String()],
    },
  );

  @override
  ModuleRoute indexerRoute(int indexerId) => ModuleRoute(
    instanceId: instanceId,
    path: searchPattern,
    query: {indexerParameter: '$indexerId'},
  );
}
