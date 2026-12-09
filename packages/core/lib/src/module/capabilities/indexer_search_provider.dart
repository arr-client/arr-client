import '../../models/indexer.dart';
import '../../models/indexer_category.dart';
import '../../models/indexer_search_type.dart';
import '../../models/release.dart';
import '../capability.dart';
import '../module_route.dart';
import '../service_result.dart';

abstract interface class IndexerSearchProvider implements Capability {
  ServiceResult<List<Indexer>> indexers();

  ServiceResult<List<IndexerCategory>> categories();

  ServiceResult<List<Release>> search(
    String term, {
    Set<int> categoryIds = const {},
    Set<int> indexerIds = const {},
    IndexerSearchType type = IndexerSearchType.search,
    int? limit,
    int offset = 0,
  });

  ServiceResult<void> grab(Release release, {int? downloadClientId});

  ServiceResult<Set<ReleaseKey>> grabMany(List<Release> releases);

  ModuleRoute entryRoute();
}
