import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

final class ProwlarrSystemAdapter extends ServarrSystemReports {
  ProwlarrSystemAdapter(this._client)
    : super(
        ServarrHealth(_client, providesDiskSpace: false),
        providesRootFolders: false,
      );

  final ServarrClient _client;

  @override
  ServiceResult<JsonObject> readStatus() =>
      _client.read('system/status', _object);

  @override
  ServiceResult<List<JsonObject>> readRootFolders() async => const Ok([]);

  @override
  ServiceResult<List<JsonObject>> readCommands() =>
      _client.read('command', _objects);

  @override
  ServiceResult<List<JsonObject>> readScheduledTasks() =>
      _client.read('system/task', _objects);

  @override
  ServiceResult<List<JsonObject>> readUpdates() =>
      _client.read('update', _objects);

  @override
  ServiceResult<JsonObject> readLog({
    required String? level,
    required int page,
    required int pageSize,
  }) => _client.read(
    'log',
    _object,
    query: {
      'page': ['$page'],
      'pageSize': ['$pageSize'],
      'sortKey': ['time'],
      'sortDirection': ['descending'],
      if (level != null) 'level': [level],
    },
  );
}

JsonObject _object(Object? json) =>
    json is JsonObject ? json : throw const FormatException('Not an object');

List<JsonObject> _objects(Object? json) => json is List<Object?>
    ? [for (final entry in json) _object(entry)]
    : throw const FormatException('Not a list');
