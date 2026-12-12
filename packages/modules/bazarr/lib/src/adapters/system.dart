import 'package:core/core.dart';

import '../api/bazarr_api.dart';
import '../models/system_records.dart';
import 'health.dart';

final class BazarrSystemAdapter implements SystemReports, EventsMemory {
  BazarrSystemAdapter(this._api) : _health = BazarrHealth(_api);

  final BazarrApi _api;

  final BazarrHealth _health;

  LogSnapshot? _log;

  @override
  void forgetEvents() => _log = null;

  @override
  bool get providesRootFolders => false;

  @override
  bool get providesTasks => true;

  @override
  bool get providesUpdates => true;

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
  ServiceResult<List<ServerUpdate>> updates() async {
    final answer = await _api.systemReleases(readReleases);
    if (answer is! Ok<List<ServerUpdate>, ServiceFailure>) return answer;
    final releases = answer.value;
    if (releases.isEmpty || releases.any((release) => release.installed)) {
      return answer;
    }
    final status = await _api.systemStatus(readStatus);
    return Ok(
      reconcileInstalled(
        releases,
        status is Ok<SystemStatus, ServiceFailure>
            ? status.value.version
            : null,
      ),
    );
  }

  @override
  ServiceResult<ServerLogPage> events({
    ServerLogLevel? atLeast,
    int page = 1,
    int pageSize = 50,
  }) async {
    var log = _log;
    if (log == null) {
      final answer = await _api.systemLogs(readLogSnapshot);
      switch (answer) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          log = _log = value;
      }
    }
    return Ok(pageOfLog(log, atLeast: atLeast, page: page, pageSize: pageSize));
  }
}
