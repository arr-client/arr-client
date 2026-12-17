import 'dart:convert';

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../models/episode_record.dart';
import '../models/json_fields.dart';
import '../models/media_record.dart';
import '../models/series_record.dart';

const _apiPath = 'api/v3';

const _noSuchRecord = 'Expected query to return 1 rows but returned 0';

const _renaming = 'renameEpisodes';

final class SonarrApi {
  SonarrApi(InstanceContext context)
    : instanceId = context.instance.id,
      _http = context.http,
      _shared = ServarrClient(
        context.http,
        apiPath: _apiPath,
        includeUnknownParameter: 'includeUnknownSeriesItems',
        refs: (record) => _refs(context.instance.id, record),
      );

  final String instanceId;

  ServarrClient get shared => _shared;

  final ServiceHttpClient _http;
  final ServarrClient _shared;

  ItemRef seriesRef(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.series, remoteId: id);

  ItemRef episodeRef(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.episode, remoteId: id);

  ServiceResult<List<JsonObject>> allSeries() => _get('series', asObjects);

  ServiceResult<JsonObject> series(int id) => _get('series/$id', asObject);

  ServiceResult<List<JsonObject>> lookup(String term) => _get(
    'series/lookup',
    asObjects,
    query: {
      'term': [term],
    },
  );

  ServiceResult<List<JsonObject>> rootFolders() =>
      _get('rootfolder', asObjects);

  ServiceResult<JsonObject> systemStatus() => _get('system/status', asObject);

  ServiceResult<List<JsonObject>> commands() => _get('command', asObjects);

  ServiceResult<int> missingCount() => _get(
    'wanted/missing',
    (json) => requireInt(asObject(json), 'totalRecords'),
    query: {
      'page': ['1'],
      'pageSize': ['1'],
      'sortKey': ['episodes.airDateUtc'],
      'sortDirection': ['descending'],
      'monitored': ['true'],
    },
  );

  ServiceResult<List<JsonObject>> scheduledTasks() =>
      _get('system/task', asObjects);

  ServiceResult<List<JsonObject>> updates() => _get('update', asObjects);

  ServiceResult<List<JsonObject>> importLists() =>
      _get('importlist', asObjects);

  ServiceResult<JsonObject> log({
    required String? level,
    required int page,
    required int pageSize,
  }) => _get(
    'log',
    asObject,
    query: {
      'page': ['$page'],
      'pageSize': ['$pageSize'],
      'sortKey': ['time'],
      'sortDirection': ['descending'],
      if (level != null) 'level': [level],
    },
  );

  ServiceResult<int> addSeries(JsonObject series) async {
    final request = ServiceRequest(
      HttpMethod.post,
      '$_apiPath/series',
      body: JsonBody(series),
    );
    switch (await _http.send(request)) {
      case Err(:final error):
        return Err(_saysItExists(error) ? const Conflict() : error.failure);
      case Ok(:final value):
        final Object? added;
        try {
          added = jsonDecode(value.text);
        } on FormatException {
          return const Err(OutcomeUnknown());
        }
        return switch (added) {
          {'id': final int id} when id > 0 => Ok(id),
          _ => const Err(OutcomeUnknown()),
        };
    }
  }

  ServiceResult<List<JsonObject>> episodes(int seriesId) async {
    final result = await _get(
      'episode',
      asObjects,
      query: {
        ..._ofSeries(seriesId),
        'includeEpisodeFile': ['true'],
        'includeImages': ['true'],
      },
    );
    if (result case Ok(:final value) when value.any(_lacksFile)) {
      final files = await episodeFiles(seriesId);
      return switch (files) {
        Ok(value: final files) => Ok([
          for (final record in value) _withFile(record, files),
        ]),
        Err(:final error) => Err(error),
      };
    }
    return result;
  }

  ServiceResult<JsonObject> episode(int id, {bool withSeries = true}) async {
    final result = await _get(
      'episode',
      (json) => switch (asObjects(json)) {
        [final record] => record,
        _ => throw const FormatException('Not one episode'),
      },
      query: {
        'episodeIds': ['$id'],
        'includeSeries': ['true'],
        'includeEpisodeFile': ['true'],
        'includeImages': ['true'],
      },
      classify: (error) =>
          _saysNoSuchRecord(error) ? const NotFound() : error.failure,
    );
    if (result is! Ok<JsonObject, ServiceFailure>) return result;
    final record = result.value;
    final needsFile = _lacksFile(record);
    final needsSeries =
        withSeries &&
        record['series'] is! Map<String, Object?> &&
        record['seriesId'] is int;
    if (!needsFile && !needsSeries) return result;
    final fileRead = needsFile
        ? _get(
            'episodefile',
            asObjects,
            query: {
              'episodeFileIds': ['${record['episodeFileId']}'],
            },
          )
        : null;
    final seriesRead = needsSeries ? series(record['seriesId']! as int) : null;
    final files = await fileRead;
    final owner = await seriesRead;
    if (files case Err(:final error)) return Err(error);
    if (owner case Err(:final error)) return Err(error);
    return Ok({
      ...record,
      if (files case Ok(:final value)) ...(_withFile(record, value)),
      if (owner case Ok(:final value)) 'series': value,
    });
  }

  ServiceResult<List<JsonObject>> episodeFiles(int seriesId) =>
      _get('episodefile', asObjects, query: _ofSeries(seriesId));

  ServiceResult<void> renamingAllowed() => shared.renamingAllowed(_renaming);

  ServiceResult<Command> rename(String command, JsonObject target) =>
      shared.startRename(_renaming, command, target);

  ServiceResult<List<JsonObject>> renamePreview(
    int seriesId, {
    int? seasonNumber,
  }) => _get(
    'rename',
    asObjects,
    query: {
      ..._ofSeries(seriesId),
      if (seasonNumber != null) 'seasonNumber': ['$seasonNumber'],
    },
  );

  ServiceResult<List<QueueItem>> queue() =>
      _shared.queue(details: _queueDetails);

  ServiceResult<List<QueueItem>> queueWithEpisodes() => _shared.queue(
    query: const {
      'includeEpisode': ['true'],
      'includeSeries': ['true'],
    },
    episode: _embeddedEpisode,
    details: _queueDetails,
  );

  ServiceResult<ResultPage<HistoryEvent>> historyWithEpisodes({
    required int page,
    HistoryFilter filter = const HistoryFilter(),
  }) async {
    if (_excludes(filter.series)) return Ok(_nothing(page));
    return _historyRead(page, filter);
  }

  bool _excludes(Set<ItemRef> series) =>
      series.isNotEmpty && _seriesIds(series, instanceId).isEmpty;

  ResultPage<T> _nothing<T>(int page) =>
      ResultPage(items: const [], page: page, hasMore: false);

  ServiceResult<ResultPage<HistoryEvent>> _historyRead(
    int page,
    HistoryFilter filter,
  ) => _shared.history(
    page: page,
    filter: {
      'includeEpisode': ['true'],
      'includeSeries': ['true'],
      ..._historyQuery(filter, instanceId),
    },
    episode: _embeddedEpisode,
  );

  ServiceResult<ResultPage<BlocklistEntry>> blocklistFiltered(
    BlocklistFilter filter, {
    required int page,
  }) async {
    if (_excludes(filter.series)) return Ok(_nothing(page));
    final result = await _shared.blocklist(
      page: page,
      images: (record) => embeddedSeriesImages(record['series']),
      filter: {
        if (_seriesIds(filter.series, instanceId) case final ids
            when ids.isNotEmpty)
          'seriesIds': ids,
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

  ServiceResult<HistoryChoices> historyChoices() async {
    final base = await _shared.importChoices();
    switch (base) {
      case Err(:final error):
        return Err(error);
      case Ok(value: final choices):
        final series = await allSeries();
        return switch (series) {
          Err(:final error) => Err(error),
          Ok(value: final records) => Ok(
            HistoryChoices(
              series:
                  [
                    for (final record in records)
                      if (record['id'] case final int id when id > 0)
                        (
                          ref: seriesRef(id),
                          name: optionalText(record, 'title') ?? '$id',
                        ),
                  ]..sort(
                    (a, b) =>
                        a.name.toLowerCase().compareTo(b.name.toLowerCase()),
                  ),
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
    }
  }

  ServiceResult<List<HistoryEvent>> seriesHistory(
    int seriesId, {
    int? seasonNumber,
  }) => _shared.itemHistory(
    'history/series',
    query: {
      ..._ofSeries(seriesId),
      if (seasonNumber != null) 'seasonNumber': ['$seasonNumber'],
    },
  );

  ServiceResult<ResultPage<HistoryEvent>> episodeHistory(
    int episodeId, {
    required int page,
  }) => _shared.history(
    page: page,
    filter: {
      'episodeId': ['$episodeId'],
    },
  );

  ServiceResult<List<ServerOption>> options() => _shared.options();

  ServiceResult<void> updateSeries(
    int id,
    void Function(JsonObject series) change,
  ) => _shared.update('series/$id', change);

  ServiceResult<void> editSeries(int id, ItemEdit changes) =>
      _shared.edit('series/$id', changes);

  ServiceResult<void> editAllSeries(List<int> ids, BulkEdit changes) =>
      _shared.bulkEdit(
        'series/editor',
        idsField: 'seriesIds',
        ids: ids,
        changes: changes,
      );

  ServiceResult<void> monitorEpisodes(
    List<int> ids, {
    required bool monitored,
  }) => _write(
    HttpMethod.put,
    'episode/monitor',
    body: JsonBody({'episodeIds': ids, 'monitored': monitored}),
  );

  ServiceResult<void> seasonPass(int id, {required String monitor}) => _write(
    HttpMethod.post,
    'seasonpass',
    body: JsonBody({
      'series': [
        {'id': id},
      ],
      'monitoringOptions': {'monitor': monitor},
    }),
    classify: (error) => switch (error.failure) {
      _ when _saysNoSuchRecord(error) => const NotFound(),
      NotFound() => const ServerError(statusCode: 404),
      final failure => failure,
    },
  );

  ServiceResult<void> seasonPassAll(List<int> ids, {required String monitor}) =>
      _write(
        HttpMethod.post,
        'seasonpass',
        body: JsonBody({
          'series': [
            for (final id in ids) {'id': id},
          ],
          'monitoringOptions': {'monitor': monitor},
        }),
        classify: (error) => switch (error.failure) {
          NotFound() => const ServerError(statusCode: 404),
          final failure => failure,
        },
      );

  ServiceResult<void> deleteAllSeries(
    List<int> ids, {
    required bool deleteFiles,
    required bool addImportListExclusion,
  }) => _write(
    HttpMethod.delete,
    'series/editor',
    body: JsonBody({
      'seriesIds': ids,
      'deleteFiles': deleteFiles,
      'addImportListExclusion': addImportListExclusion,
    }),
    classify: (error) => switch (error.failure) {
      NotFound() => const ServerError(statusCode: 404),
      final failure => failure,
    },
  );

  ServiceResult<void> deleteSeries(
    int id, {
    required bool deleteFiles,
    required bool addImportListExclusion,
  }) => _write(
    HttpMethod.delete,
    'series/$id',
    query: {
      'deleteFiles': ['$deleteFiles'],
      'addImportListExclusion': ['$addImportListExclusion'],
    },
    classify: (error) =>
        _saysNoSuchRecord(error) ? const NotFound() : error.failure,
  );

  ServiceResult<void> deleteEpisodeFile(int id) =>
      _write(HttpMethod.delete, 'episodefile/$id');

  ServiceResult<void> deleteEpisodeFiles(List<int> ids) => _write(
    HttpMethod.delete,
    'episodefile/bulk',
    body: JsonBody({'episodeFileIds': ids}),
  );

  ServiceResult<void> editEpisodeFiles(List<JsonObject> changes) =>
      _write(HttpMethod.put, 'episodefile/bulk', body: JsonBody(changes));

  ServiceResult<List<JsonObject>> qualityDefinitions() =>
      _get('qualitydefinition', asObjects);

  ServiceResult<List<JsonObject>> languages() => _get('language', asObjects);

  static Map<String, List<String>> _ofSeries(int id) => {
    'seriesId': ['$id'],
  };

  ServiceResult<void> _write(
    HttpMethod method,
    String path, {
    Map<String, List<String>> query = const {},
    RequestBody? body,
    ServiceFailure Function(HttpError error)? classify,
  }) async {
    final request = ServiceRequest(
      method,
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
    ServiceFailure Function(HttpError error)? classify,
  }) async {
    final request = ServiceRequest(
      HttpMethod.get,
      '$_apiPath/$path',
      query: query,
    );
    switch (await _http.send(request)) {
      case Err(:final error):
        return Err(classify?.call(error) ?? error.failure);
      case Ok(:final value):
        try {
          return Ok(decode(jsonDecode(value.text)));
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }
}

bool _lacksFile(JsonObject record) =>
    record['hasFile'] == true &&
    record['episodeFile'] is! Map<String, Object?> &&
    record['episodeFileId'] is int &&
    (record['episodeFileId']! as int) > 0;

JsonObject _withFile(JsonObject record, List<JsonObject> files) {
  if (!_lacksFile(record)) return record;
  for (final file in files) {
    if (file['id'] == record['episodeFileId']) {
      return {...record, 'episodeFile': file};
    }
  }
  return record;
}

bool _saysNoSuchRecord(HttpError error) {
  final response = error.response;
  return response != null &&
      response.statusCode == 500 &&
      response.text.contains(_noSuchRecord);
}

bool _saysItExists(HttpError error) {
  final response = error.response;
  if (error.failure is! Validation || response == null) return false;
  final Object? refusals;
  try {
    refusals = jsonDecode(response.text);
  } on FormatException {
    return false;
  }
  return refusals is List<Object?> &&
      refusals.any(
        (refusal) => switch (refusal) {
          {'errorCode': 'SeriesExistsValidator'} => true,
          _ => false,
        },
      );
}

ServarrRefs _refs(String instanceId, JsonObject record) {
  ItemRef? ref(MediaKind kind, String field) => switch (record[field]) {
    final int id when id > 0 => ItemRef(
      instanceId: instanceId,
      kind: kind,
      remoteId: id,
    ),
    _ => null,
  };
  return (
    item: ref(MediaKind.episode, 'episodeId'),
    parent: ref(MediaKind.series, 'seriesId'),
  );
}

QueueDetails _queueDetails(JsonObject record) => QueueDetails(
  seriesTitle: switch (record['series']) {
    final JsonObject series => optionalText(series, 'title'),
    _ => null,
  },
  indexer: optionalText(record, 'indexer'),
  added: _instant(record['added']),
  estimatedCompletion: _instant(record['estimatedCompletionTime']),
  languages: switch (record['languages']) {
    final List<Object?> languages => [
      for (final language in languages.whereType<JsonObject>())
        if (optionalText(language, 'name') case final name?)
          if (name != 'Unknown') name,
    ],
    _ => const [],
  },
  customFormatScore: switch (record['customFormatScore']) {
    final int score => score,
    _ => null,
  },
  outputPath: optionalText(record, 'outputPath'),
);

DateTime? _instant(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;

QueueEpisode? _embeddedEpisode(JsonObject record) {
  final episode = record['episode'];
  if (episode is! JsonObject) return null;
  final season = episode['seasonNumber'];
  final number = episode['episodeNumber'];
  if (season is! int || number is! int) return null;
  return QueueEpisode(
    seasonNumber: season,
    episodeNumber: number,
    seriesType: switch (record['series']) {
      final JsonObject series => readSeriesType(series['seriesType']),
      _ => SeriesType.standard,
    },
    absoluteEpisodeNumber: optionalPositive(episode, 'absoluteEpisodeNumber'),
    airDay: episodeAirDay(episode),
    images: [
      ...readImages(episode['images']),
      ...embeddedSeriesImages(record['series']),
    ],
  );
}

const _historyEventTypeIds = {
  HistoryEventType.grabbed: 1,
  HistoryEventType.imported: 3,
  HistoryEventType.failed: 4,
  HistoryEventType.deleted: 5,
  HistoryEventType.renamed: 6,
  HistoryEventType.ignored: 7,
};

Map<String, List<String>> _historyQuery(
  HistoryFilter filter,
  String instanceId,
) => {
  if (_historyEventTypeIds[filter.eventType] case final id?)
    'eventType': ['$id'],
  if (_seriesIds(filter.series, instanceId) case final ids when ids.isNotEmpty)
    'seriesIds': ids,
  if (filter.qualities.isNotEmpty)
    'quality': [for (final id in filter.qualities) '$id'],
  if (filter.languages.isNotEmpty)
    'languages': [for (final id in filter.languages) '$id'],
};

List<String> _seriesIds(Set<ItemRef> series, String instanceId) => [
  for (final ref in series)
    if (ref.instanceId == instanceId) '${ref.remoteId}',
];
