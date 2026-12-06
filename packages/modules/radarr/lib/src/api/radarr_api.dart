import 'dart:convert';

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

const _apiPath = 'api/v3';

final class RadarrApi {
  RadarrApi(InstanceContext context)
    : _http = context.http,
      shared = ServarrClient(
        context.http,
        apiPath: _apiPath,
        includeUnknownParameter: 'includeUnknownMovieItems',
        refs: (record) => (
          item: switch (record['movieId']) {
            final int id when id > 0 => ItemRef(
              instanceId: context.instance.id,
              kind: MediaKind.movie,
              remoteId: id,
            ),
            _ => null,
          },
          parent: null,
        ),
      );

  final ServiceHttpClient _http;

  final ServarrClient shared;

  ServiceResult<List<JsonObject>> movies() => _get('movie', _objects);

  ServiceResult<JsonObject> movie(int id) => _get('movie/$id', _object);

  ServiceResult<List<JsonObject>> movieFiles(int movieId) =>
      _get('moviefile', _objects, query: _ofMovie(movieId));

  ServiceResult<List<JsonObject>> credits(int movieId) =>
      _get('credit', _objects, query: _ofMovie(movieId));

  ServiceResult<List<JsonObject>> lookup(String term) => _get(
    'movie/lookup',
    _objects,
    query: {
      'term': [term],
    },
  );

  ServiceResult<List<JsonObject>> rootFolders() => _get('rootfolder', _objects);

  ServiceResult<JsonObject> systemStatus() => _get('system/status', _object);

  ServiceResult<List<JsonObject>> commands() => _get('command', _objects);

  ServiceResult<List<JsonObject>> scheduledTasks() =>
      _get('system/task', _objects);

  ServiceResult<List<JsonObject>> updates() => _get('update', _objects);

  ServiceResult<JsonObject> log({
    required String? level,
    required int page,
    required int pageSize,
  }) => _get(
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

  Future<Result<ServiceResponse, HttpError>> addMovie(JsonObject movie) =>
      _http.send(
        ServiceRequest(
          HttpMethod.post,
          '$_apiPath/movie',
          body: JsonBody(movie),
        ),
      );

  ServiceResult<void> deleteMovie(
    int id, {
    required bool deleteFiles,
    required bool addImportExclusion,
  }) => _delete(
    'movie/$id',
    query: {
      'deleteFiles': ['$deleteFiles'],
      'addImportExclusion': ['$addImportExclusion'],
    },
  );

  ServiceResult<void> deleteMovieFile(int id) => _delete('moviefile/$id');

  ServiceResult<List<QueueItem>> queue() => shared.queue();

  ServiceResult<List<HistoryEvent>> movieHistory(int movieId) =>
      shared.itemHistory('history/movie', query: _ofMovie(movieId));

  ServiceResult<List<ServerOption>> options() => shared.options();

  static Map<String, List<String>> _ofMovie(int id) => {
    'movieId': ['$id'],
  };

  static JsonObject _object(Object? json) =>
      json is JsonObject ? json : throw const FormatException('Not an object');

  static List<JsonObject> _objects(Object? json) => json is List<Object?>
      ? [for (final entry in json) _object(entry)]
      : throw const FormatException('Not a list');

  ServiceResult<void> _delete(
    String path, {
    Map<String, List<String>> query = const {},
  }) async {
    final request = ServiceRequest(
      HttpMethod.delete,
      '$_apiPath/$path',
      query: query,
    );
    return switch (await _http.send(request)) {
      Ok() => const Ok(null),
      Err(:final error) => Err(error.failure),
    };
  }

  ServiceResult<T> _get<T>(
    String path,
    T Function(Object? json) decode, {
    Map<String, List<String>> query = const {},
  }) async {
    final request = ServiceRequest(
      HttpMethod.get,
      '$_apiPath/$path',
      query: query,
    );
    switch (await _http.send(request)) {
      case Err(:final error):
        return Err(error.failure);
      case Ok(:final value):
        try {
          return Ok(decode(jsonDecode(value.text)));
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }
}
