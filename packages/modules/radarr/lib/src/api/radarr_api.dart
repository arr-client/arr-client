import 'dart:convert';

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../models/image_record.dart';
import '../models/json_fields.dart';
import '../models/queue_record.dart';

const _apiPath = 'api/v3';

const _renaming = 'renameMovies';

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

  ServiceResult<List<JsonObject>> collections() => _get('collection', _objects);

  ServiceResult<List<JsonObject>> extraFiles(int movieId) =>
      _get('extrafile', _objects, query: _ofMovie(movieId));

  ServiceResult<void> setCollectionsMonitored(
    List<int> ids, {
    required bool monitored,
  }) async {
    final request = ServiceRequest(
      HttpMethod.put,
      '$_apiPath/collection',
      body: JsonBody({'collectionIds': ids, 'monitored': monitored}),
    );
    return switch (await _http.send(request)) {
      Ok() => const Ok(null),
      Err(:final error) => Err(error.failure),
    };
  }

  ServiceResult<void> renamingAllowed() => shared.renamingAllowed(_renaming);

  ServiceResult<Command> rename(String command, JsonObject target) =>
      shared.startRename(_renaming, command, target);

  ServiceResult<List<JsonObject>> renamePreview(int movieId) =>
      _get('rename', _objects, query: _ofMovie(movieId));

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

  ServiceResult<int> missingMovieCount() => _get(
    'wanted/missing',
    (json) => requireInt(_object(json), 'totalRecords'),
    query: {
      'page': ['1'],
      'pageSize': ['1'],
      'sortKey': ['movieMetadata.sortTitle'],
      'sortDirection': ['ascending'],
      'monitored': ['true'],
    },
  );

  ServiceResult<List<JsonObject>> updates() => _get('update', _objects);

  ServiceResult<List<JsonObject>> importLists() => _get('importlist', _objects);

  ServiceResult<List<JsonObject>> importListMovies() =>
      _get('importlist/movie', _objects);

  ServiceResult<List<JsonObject>> qualityProfiles() =>
      _get('qualityprofile', _objects);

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

  ServiceResult<void> deleteMovies(
    List<int> ids, {
    required bool deleteFiles,
    required bool addImportExclusion,
  }) => _delete(
    'movie/editor',
    body: JsonBody({
      'movieIds': ids,
      'deleteFiles': deleteFiles,
      'addImportExclusion': addImportExclusion,
    }),
    classify: (error) => switch (error.failure) {
      NotFound() => const ServerError(statusCode: 404),
      final failure => failure,
    },
  );

  ServiceResult<void> deleteMovieFile(int id) => _delete('moviefile/$id');

  ServiceResult<void> editMovieFile(JsonObject change) async {
    final request = ServiceRequest(
      HttpMethod.put,
      '$_apiPath/moviefile/editor',
      body: JsonBody(change),
    );
    return switch (await _http.send(request)) {
      Ok() => const Ok(null),
      Err(:final error) => Err(error.failure),
    };
  }

  ServiceResult<List<JsonObject>> qualityDefinitions() =>
      _get('qualitydefinition', _objects);

  ServiceResult<List<JsonObject>> languages() => _get('language', _objects);

  ServiceResult<List<QueueItem>> queue() => shared.queue(
    query: const {
      'includeMovie': ['true'],
    },
    details: queueDetails,
    movie: queueMovie,
  );

  ServiceResult<ResultPage<HistoryEvent>> historyPage({
    required int page,
    HistoryFilter filter = const HistoryFilter(),
  }) => shared.history(
    page: page,
    images: _embeddedMovieImages,
    filter: {
      'includeMovie': const ['true'],
      ..._historyQuery(filter),
    },
  );

  ServiceResult<ResultPage<BlocklistEntry>> blocklistFiltered(
    BlocklistFilter filter, {
    required int page,
  }) async {
    final result = await shared.blocklist(
      page: page,
      images: _embeddedMovieImages,
      filter: {
        if (filter.protocols.length == 1 &&
            filter.protocols.single != DownloadProtocol.unknown)
          'protocols': [filter.protocols.single.name],
      },
    );
    return switch (result) {
      Ok(:final value) => Ok(
        ResultPage(
          items: [
            for (final entry in value.items)
              if (filter.matches(entry)) entry,
          ],
          page: value.page,
          hasMore: value.hasMore,
          total: value.total,
        ),
      ),
      Err() => result,
    };
  }

  ServiceResult<HistoryChoices> historyChoices() async =>
      switch (await shared.importChoices()) {
        Err(:final error) => Err(error),
        Ok(value: final choices) => Ok(
          HistoryChoices(
            qualities: [
              for (final quality in choices.qualities)
                (id: quality.id, name: quality.name),
            ],
            languages: [
              for (final language in choices.languages)
                (id: language.id, name: language.name),
            ],
          ),
        ),
      };

  ServiceResult<List<HistoryEvent>> movieHistory(int movieId) =>
      shared.itemHistory('history/movie', query: _ofMovie(movieId));

  ServiceResult<List<ServerOption>> options() => shared.options();

  static const _eventTypeIds = {
    HistoryEventType.grabbed: 1,
    HistoryEventType.imported: 3,
    HistoryEventType.failed: 4,
    HistoryEventType.deleted: 6,
    HistoryEventType.renamed: 8,
    HistoryEventType.ignored: 9,
  };

  static List<MediaImage> _embeddedMovieImages(JsonObject record) =>
      switch (record['movie']) {
        final JsonObject movie => readImages(movie),
        _ => const [],
      };

  static Map<String, List<String>> _historyQuery(HistoryFilter filter) => {
    if (_eventTypeIds[filter.eventType] case final id?) 'eventType': ['$id'],
    if (filter.qualities.isNotEmpty)
      'quality': [for (final id in filter.qualities) '$id'],
    if (filter.languages.isNotEmpty)
      'languages': [for (final id in filter.languages) '$id'],
  };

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
    RequestBody? body,
    ServiceFailure Function(HttpError error)? classify,
  }) async {
    final request = ServiceRequest(
      HttpMethod.delete,
      '$_apiPath/$path',
      query: query,
      body: body,
    );
    return switch (await _http.send(request)) {
      Ok() => const Ok(null),
      Err(:final error) => Err(classify?.call(error) ?? error.failure),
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
