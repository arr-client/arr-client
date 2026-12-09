library;

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../api/readarr_api.dart';

final class ReadarrSystemAdapter extends ServarrSystemReports {
  ReadarrSystemAdapter(this._api) : super(ServarrHealth(_api.shared));

  final ReadarrApi _api;

  @override
  ServiceResult<JsonObject> readStatus() => _api.systemStatus();

  @override
  ServiceResult<List<JsonObject>> readRootFolders() => _api.rootFolders();

  @override
  ServiceResult<List<JsonObject>> readCommands() => _api.commands();

  @override
  ServiceResult<List<JsonObject>> readScheduledTasks() => _api.scheduledTasks();

  @override
  ServiceResult<List<JsonObject>> readUpdates() => _api.updates();

  @override
  ServiceResult<JsonObject> readLog({
    required String? level,
    required int page,
    required int pageSize,
  }) => _api.log(level: level, page: page, pageSize: pageSize);
}
