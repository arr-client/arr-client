import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../models/indexer_records.dart';
import '../search_route.dart';

final class ProwlarrIndexerSearchAdapter implements IndexerSearchProvider {
  ProwlarrIndexerSearchAdapter(this._client, this.instanceId);

  final ServarrClient _client;

  final String instanceId;

  @override
  ServiceResult<List<Indexer>> indexers() async {
    switch (await _client.read('indexerstatus', indexerFailures)) {
      case Err(:final error):
        return Err(error);
      case Ok(value: final failures):
        return _client.read(
          'indexer',
          (json) => indexerRecords(json, failures),
        );
    }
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
  }) async {
    if (term.trim().isEmpty) return const Err(Validation([]));
    return _client.textSearch({
      'query': [term],
      'type': [type.name],
      if (categoryIds.isNotEmpty)
        'categories': [for (final id in categoryIds) '$id'],
      if (indexerIds.isNotEmpty)
        'indexerIds': [for (final id in indexerIds) '$id'],
    });
  }

  @override
  ServiceResult<void> grab(Release release) =>
      _client.grab(release, path: 'search');

  @override
  ModuleRoute entryRoute() =>
      ModuleRoute(instanceId: instanceId, path: searchPattern);
}
