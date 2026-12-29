import '../../models/subtitle_provider_counts.dart';
import '../../models/subtitle_summary.dart';
import '../../models/subtitle_waiting.dart';
import '../module_route.dart';
import '../service_result.dart';
import 'subtitle_provider.dart';

enum SubtitleEntryTab { wanted, history, browse }

abstract interface class SubtitleOverview implements SubtitleProvider {
  ServiceResult<SubtitleSummary> summary();

  ServiceResult<SubtitleProviderCounts> providerCounts();

  ServiceResult<List<SubtitleWaiting>> waiting();

  ModuleRoute tabRoute(SubtitleEntryTab tab);

  ModuleRoute providersRoute();
}
