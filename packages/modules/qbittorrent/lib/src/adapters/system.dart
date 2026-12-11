library;

import 'package:core/core.dart';

import '../api/qbittorrent_api.dart';
import '../models/log_snapshot.dart';
import '../models/system_info.dart';

final class QbittorrentSystem
    implements SystemReports, EventsMemory, WithoutHealthAlerts {
  QbittorrentSystem(this._api, [this._health]);

  final QbittorrentApi _api;

  final HealthProvider? _health;

  LogSnapshot? _log;

  @override
  void forgetEvents() => _log = null;

  @override
  bool get providesRootFolders => false;

  @override
  bool get providesTasks => false;

  @override
  bool get providesUpdates => false;

  @override
  bool get providesDiskSpace => _health?.providesDiskSpace ?? false;

  @override
  ServiceResult<List<HealthIssue>> health() async =>
      await _health?.health() ?? const Ok([]);

  @override
  ServiceResult<List<DiskSpace>> diskSpace() async =>
      await _health?.diskSpace() ?? const Ok([]);

  @override
  ServiceResult<List<RootFolder>> rootFolders() async => const Ok([]);

  @override
  ServiceResult<List<ServerTask>> tasks() async => const Ok([]);

  @override
  ServiceResult<List<ScheduledTask>> scheduledTasks() async => const Ok([]);

  @override
  ServiceResult<List<ServerUpdate>> updates() async => const Ok([]);

  @override
  ServiceResult<SystemStatus> systemStatus() async {
    final version = await _api.appVersion();
    if (version is Err<String, ServiceFailure>) return Err(version.error);
    final text = (version as Ok<String, ServiceFailure>).value;
    final webApi = await _api.webapiVersion();
    if (webApi is Err<String, ServiceFailure> && _fatal(webApi.error)) {
      return Err(webApi.error);
    }
    final build = await _api.buildInfo();
    if (build is Err<String, ServiceFailure> && _fatal(build.error)) {
      return Err(build.error);
    }
    final status = statusOf(
      version: text,
      webApi: webApi is Ok<String, ServiceFailure> ? webApi.value : null,
      buildInfo: build is Ok<String, ServiceFailure> ? build.value : null,
    );
    return status == null ? const Err(MalformedResponse()) : Ok(status);
  }

  @override
  ServiceResult<ServerLogPage> events({
    ServerLogLevel? atLeast,
    int page = 1,
    int pageSize = 50,
  }) async {
    var log = _log;
    if (log == null) {
      switch (await _api.mainLog()) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          log = await readLogSnapshot(value);
          if (log == null) return const Err(MalformedResponse());
          _log = log;
      }
    }
    return Ok(pageOfLog(log, atLeast: atLeast, page: page, pageSize: pageSize));
  }

  bool _fatal(ServiceFailure failure) =>
      failure is! NotFound && failure is! MalformedResponse;
}
