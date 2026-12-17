import '../../models/indexer_stat.dart';
import '../module_route.dart';
import '../service_result.dart';
import 'indexer_search_provider.dart';

abstract interface class IndexerStatistics implements IndexerSearchProvider {
  ServiceResult<List<IndexerStat>> indexerStatistics({
    required DateTime from,
    required DateTime to,
  });

  ServiceResult<IndexerReport> indexerReport({
    required DateTime from,
    required DateTime to,
  });

  ModuleRoute indexerRoute(int indexerId);
}
