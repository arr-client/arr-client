import 'package:core/core.dart';

import '../api/bazarr_api.dart';
import '../models/system_records.dart';
import 'health.dart';

final class BazarrSystemAdapter implements SystemReports {
  BazarrSystemAdapter(this._api) : _health = BazarrHealth(_api);

  final BazarrApi _api;

  final BazarrHealth _health;

  @override
  bool get providesRootFolders => false;

  @override
  bool get providesDiskSpace => false;

  @override
  ServiceResult<List<HealthIssue>> health() => _health.health();

  @override
  ServiceResult<List<DiskSpace>> diskSpace() async => const Ok([]);

  @override
  ServiceResult<SystemStatus> systemStatus() => _api.systemStatus(readStatus);

  @override
  ServiceResult<List<RootFolder>> rootFolders() async => const Ok([]);

  @override
  ServiceResult<List<ServerTask>> tasks() async =>
      switch (await _api.systemJobs(readJobs)) {
        Err(error: ProxyInterception() || NotFound()) => const Ok([]),
        final answer => answer,
      };

  @override
  ServiceResult<List<ScheduledTask>> scheduledTasks() =>
      _api.systemTasks(readScheduled);

  @override
  ServiceResult<List<ServerUpdate>> updates() =>
      _api.systemReleases(readReleases);

  @override
  ServiceResult<ServerLogPage> events({
    ServerLogLevel? atLeast,
    int page = 1,
    int pageSize = 50,
  }) => _api.systemLogs(
    (json) => readLogs(json, atLeast: atLeast, page: page, pageSize: pageSize),
  );
}
