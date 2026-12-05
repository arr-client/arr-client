import '../../cache/cached.dart';
import '../../models/bulk_edit.dart';
import '../../models/credit.dart';
import '../../models/item_edit.dart';
import '../../models/item_ref.dart';
import '../../models/library_item.dart';
import '../../models/media_file.dart';
import '../../models/media_kind.dart';
import '../../models/media_target.dart';
import '../../models/monitor_option.dart';
import '../../models/server_option.dart';
import '../capability.dart';
import '../module_route.dart';
import '../service_result.dart';

abstract interface class LibraryProvider implements Capability {
  MediaKind get itemKind;

  List<MonitorOption> get monitorOptions;

  ServiceResult<List<LibraryItem>> list();

  ServiceResult<LibraryItem> item(ItemRef ref);

  ServiceResult<List<LibraryItem>> children(ItemRef parent);

  ServiceResult<Cached<List<LibraryItem>>?> cachedList();

  ServiceResult<Cached<LibraryItem>?> cachedItem(ItemRef ref);

  ServiceResult<Cached<List<LibraryItem>>?> cachedChildren(ItemRef parent);

  ServiceResult<List<MediaFile>> files(ItemRef ref);

  ServiceResult<List<ServerOption>> options();

  ServiceResult<Cached<List<ServerOption>>?> cachedOptions();

  ServiceResult<List<Credit>> credits(ItemRef ref);

  ServiceResult<void> setMonitored(MediaTarget target, bool monitored);

  ServiceResult<void> applyMonitorOption(ItemRef ref, String optionId);

  ServiceResult<void> edit(ItemRef ref, ItemEdit changes);

  ServiceResult<void> bulkEdit(List<ItemRef> refs, BulkEdit changes);

  ServiceResult<void> delete(
    ItemRef ref, {
    required bool deleteFiles,
    required bool addImportExclusion,
  });

  ServiceResult<void> deleteFile(MediaFile file);

  ModuleRoute detailRoute(ItemRef ref);
}
