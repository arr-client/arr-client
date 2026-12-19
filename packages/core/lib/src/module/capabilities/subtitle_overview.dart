import '../../models/subtitle_provider_counts.dart';
import '../../models/subtitle_summary.dart';
import '../module_route.dart';
import '../service_result.dart';
import 'subtitle_provider.dart';

enum SubtitleEntryTab { wanted, history, browse }

abstract interface class SubtitleOverview implements SubtitleProvider {
  ServiceResult<SubtitleSummary> summary();

  ServiceResult<SubtitleProviderCounts> providerCounts();

  ModuleRoute tabRoute(SubtitleEntryTab tab);

  ModuleRoute providersRoute();
}
