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
  });

  ServiceResult<void> grab(Release release);

  ModuleRoute entryRoute();
}
