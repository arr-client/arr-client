library;

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../api/sonarr_api.dart';
import '../models/json_fields.dart';

final class SonarrSystemAdapter implements SystemReports {
  SonarrSystemAdapter(this._api) : _health = ServarrHealth(_api.shared);

  final SonarrApi _api;
  final ServarrHealth _health;

  @override
  bool get providesDiskSpace => _health.providesDiskSpace;

  @override
  ServiceResult<List<HealthIssue>> health() => _health.health();

  @override
  ServiceResult<List<DiskSpace>> diskSpace() => _health.diskSpace();

  @override
  ServiceResult<SystemStatus> systemStatus() async =>
      switch (await _api.systemStatus()) {
        Ok(:final value) => _guarded(() => _status(value)),
        Err(:final error) => Err(error),
      };

  @override
  ServiceResult<List<RootFolder>> rootFolders() async =>
      switch (await _api.rootFolders()) {
        Ok(:final value) => _guarded(
          () => [for (final record in value) _rootFolder(record)],
        ),
        Err(:final error) => Err(error),
      };

  @override
  ServiceResult<List<ServerTask>> tasks() async =>
      switch (await _api.commands()) {
        Ok(:final value) => _guarded(
          () => [for (final record in value) _task(record)],
        ),
        Err(:final error) => Err(error),
      };

  @override
  ServiceResult<List<ScheduledTask>> scheduledTasks() async =>
      switch (await _api.scheduledTasks()) {
        Ok(:final value) => _guarded(
          () => [for (final record in value) _scheduled(record)],
        ),
        Err(:final error) => Err(error),
      };

  @override
  ServiceResult<List<ServerUpdate>> updates() async =>
      switch (await _api.updates()) {
        Ok(:final value) => _guarded(
          () => [for (final record in value) _update(record)],
        ),
        Err(:final error) => Err(error),
      };

  @override
  ServiceResult<ServerLogPage> events({
    ServerLogLevel? atLeast,
    int page = 1,
    int pageSize = 50,
  }) async => switch (await _api.log(
    level: switch (atLeast) {
      ServerLogLevel.info => 'info',
      ServerLogLevel.warn => 'warn',
      ServerLogLevel.error => 'error',
      _ => null,
    },
    page: page,
    pageSize: pageSize,
  )) {
    Ok(:final value) => _guarded(() => _logPage(value, page)),
    Err(:final error) => Err(error),
  };
}

Result<T, ServiceFailure> _guarded<T>(T Function() read) {
  try {
    return Ok(read());
  } on FormatException {
    return const Err(MalformedResponse());
  }
}

DateTime? _time(JsonObject record, String field) =>
    switch (optionalText(record, field)) {
      final text? => DateTime.tryParse(text)?.toUtc(),
      null => null,
    };

bool _flag(JsonObject record, String field) => record[field] == true;

SystemStatus _status(JsonObject record) => SystemStatus(
  version: requireText(record, 'version'),
  instanceName: optionalText(record, 'instanceName'),
  branch: optionalText(record, 'branch'),
  buildTime: _time(record, 'buildTime'),
  startTime: _time(record, 'startTime'),
  mode: optionalText(record, 'mode'),
  urlBase: optionalText(record, 'urlBase'),
  runtimeName: optionalText(record, 'runtimeName'),
  runtimeVersion: optionalText(record, 'runtimeVersion'),
  osName: optionalText(record, 'osName'),
  osVersion: optionalText(record, 'osVersion'),
  databaseType: optionalText(record, 'databaseType'),
  databaseVersion: optionalText(record, 'databaseVersion'),
  migrationVersion: switch (record['migrationVersion']) {
    final int value => value,
    _ => null,
  },
  appDataPath: optionalText(record, 'appData'),
  startupPath: optionalText(record, 'startupPath'),
  packageVersion: optionalText(record, 'packageVersion'),
  packageAuthor: optionalText(record, 'packageAuthor'),
  packageUpdateMechanism: optionalText(record, 'packageUpdateMechanism'),
  isDocker: _flag(record, 'isDocker'),
  isContainerized: _flag(record, 'isContainerized'),
);

RootFolder _rootFolder(JsonObject record) => RootFolder(
  id: requireInt(record, 'id'),
  path: requireText(record, 'path'),
  accessible: record['accessible'] != false,
  freeSpace: switch (record['freeSpace']) {
    final int value when value >= 0 => value,
    _ => null,
  },
  unmappedCount: switch (record['unmappedFolders']) {
    final List<Object?> folders => folders.length,
    _ => 0,
  },
);

ServerTask _task(JsonObject record) => ServerTask(
  id: requireInt(record, 'id'),
  name: requireText(record, 'name'),
  label: optionalText(record, 'commandName'),
  status:
      CommandStatus.values.asNameMap()[requireText(record, 'status')] ??
      CommandStatus.unknown,
  queued: _time(record, 'queued'),
  started: _time(record, 'started'),
);

DateTime? _realTime(JsonObject record, String field) =>
    switch (_time(record, field)) {
      final time? when time.year > 1 => time,
      _ => null,
    };

final _span = RegExp(r'^(?:(\d+)\.)?(\d+):(\d{2}):(\d{2})(?:\.(\d+))?$');

Duration? _duration(JsonObject record, String field) {
  final match = switch (optionalText(record, field)) {
    final text? => _span.firstMatch(text),
    null => null,
  };
  if (match == null) return null;
  final days = int.tryParse(match[1] ?? '0') ?? 0;
  final fraction = (match[5] ?? '').padRight(6, '0').substring(0, 6);
  return Duration(
    days: days,
    hours: int.parse(match[2]!),
    minutes: int.parse(match[3]!),
    seconds: int.parse(match[4]!),
    microseconds: int.parse(fraction),
  );
}

ScheduledTask _scheduled(JsonObject record) {
  final started = _realTime(record, 'lastStartTime');
  return ScheduledTask(
    id: requireInt(record, 'id'),
    name: requireText(record, 'name'),
    command: optionalText(record, 'taskName'),
    interval: Duration(
      minutes: switch (record['interval']) {
        final int minutes when minutes > 0 => minutes,
        _ => 0,
      },
    ),
    lastRun: started == null ? null : _realTime(record, 'lastExecution'),
    nextRun: _realTime(record, 'nextExecution'),
    lastDuration: started == null ? null : _duration(record, 'lastDuration'),
  );
}

List<String> _lines(Object? value) => switch (value) {
  final List<Object?> items => [
    for (final item in items)
      if (item is String && item.trim().isNotEmpty) item.trim(),
  ],
  _ => const [],
};

ServerUpdate _update(JsonObject record) {
  final changes = switch (record['changes']) {
    final JsonObject found => found,
    _ => const <String, Object?>{},
  };
  return ServerUpdate(
    version: requireText(record, 'version'),
    installed: _flag(record, 'installed'),
    latest: _flag(record, 'latest'),
    installable: switch (record['installable']) {
      final bool value => value,
      _ => null,
    },
    branch: optionalText(record, 'branch'),
    releasedAt: _realTime(record, 'releaseDate'),
    installedOn: _realTime(record, 'installedOn'),
    added: _lines(changes['new']),
    fixed: _lines(changes['fixed']),
  );
}

ServerLogLevel _level(JsonObject record) =>
    ServerLogLevel.values.asNameMap()[optionalText(
      record,
      'level',
    )?.toLowerCase()] ??
    ServerLogLevel.unknown;

ServerLogPage _logPage(JsonObject page, int asked) {
  final records = switch (page['records']) {
    final List<Object?> items => items,
    null => const <Object?>[],
    _ => throw const FormatException('Records are not a list'),
  };
  return ServerLogPage(
    page: asked,
    total: switch (page['totalRecords']) {
      final int count when count >= 0 => count,
      _ => records.length,
    },
    entries: [
      for (final item in records)
        if (item is JsonObject)
          ServerLogEntry(
            id: requireInt(item, 'id'),
            level: _level(item),
            message: optionalText(item, 'message') ?? '',
            time: _time(item, 'time'),
            logger: optionalText(item, 'logger'),
            exception: optionalText(item, 'exception'),
            exceptionType: optionalText(item, 'exceptionType'),
          ),
    ],
  );
}
