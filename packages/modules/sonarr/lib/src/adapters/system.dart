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
