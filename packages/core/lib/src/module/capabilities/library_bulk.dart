import '../../models/item_ref.dart';
import '../../models/monitor_option.dart';
import '../service_result.dart';
import 'library_provider.dart';

abstract interface class LibraryBulk implements LibraryProvider {
  List<MonitorOption> get bulkMonitorOptions;

  ServiceResult<void> bulkMonitoring(List<ItemRef> refs, String optionId);

  ServiceResult<void> bulkRename(List<ItemRef> refs);

  ServiceResult<void> bulkDelete(
    List<ItemRef> refs, {
    required bool deleteFiles,
    required bool addImportExclusion,
  });
}

abstract interface class LibraryRenameCheck implements LibraryBulk {
  ServiceResult<void> checkRename();
}
