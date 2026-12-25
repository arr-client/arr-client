import 'dart:convert';
import 'dart:isolate';

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../models/json_fields.dart';
import '../models/library_record.dart';
import '../models/media_record.dart';
import '../models/queue_record.dart';

const _apiPath = 'api/v1';

const _renaming = 'renameTracks';

final class LidarrApi {
  LidarrApi(InstanceContext context)
    : instanceId = context.instance.id,
      _http = context.http,
      shared = ServarrClient(
        context.http,
        apiPath: _apiPath,
        includeUnknownParameter: 'includeUnknownArtistItems',
        refs: (record) => _refs(context.instance.id, record),
        hasMetadataProfiles: true,
        correctsLanguages: false,
      );

  final String instanceId;

  final ServarrClient shared;

  final ServiceHttpClient _http;

  ItemRef artistRef(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.artist, remoteId: id);

  ItemRef albumRef(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.album, remoteId: id);

  ItemRef trackRef(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.track, remoteId: id);

  ServiceResult<List<JsonObject>> artists() => shared.read('artist', asObjects);

  ServiceResult<List<JsonObject>> artistsByMusicBrainzId(String id) =>
      shared.read(
        'artist',
        asObjects,
        query: {
          'mbId': [id],
        },
      );

  ServiceResult<List<JsonObject>> albumsByMusicBrainzId(String id) =>
      shared.read(
        'album',
        asObjects,
        query: {
          'foreignAlbumId': [id],
        },
      );

  ServiceResult<Command> searchAlbum(int id) =>
      shared.startCommand('AlbumSearch', {
        'albumIds': [id],
      });

  ServiceResult<JsonObject> artist(int id) =>
      shared.read('artist/$id', asObject);

  ServiceResult<List<JsonObject>> albums(int artistId) =>
      shared.read('album', asObjects, query: _ofArtist(artistId));

  ServiceResult<List<JsonObject>> unmonitoredAlbumRecords() async {
    switch (await _http.send(
      ServiceRequest(HttpMethod.get, '$_apiPath/album'),
    )) {
      case Err(:final error):
        return Err(error.failure);
      case Ok(:final value):
        final bytes = value.bytes;
        final records = await Isolate.run(() => unmonitoredRecords(bytes));
        return records == null ? const Err(MalformedResponse()) : Ok(records);
    }
  }

  ServiceResult<Map<String, int>> albumTypeCounts() async {
    switch (await _http.send(
      ServiceRequest(HttpMethod.get, '$_apiPath/album'),
    )) {
      case Err(:final error):
        return Err(error.failure);
      case Ok(:final value):
        final bytes = value.bytes;
        final counts = await Isolate.run(() => countAlbumTypes(bytes));
        return counts == null ? const Err(MalformedResponse()) : Ok(counts);
    }
  }

  ServiceResult<JsonObject> album(int id) => shared.read('album/$id', asObject);

  ServiceResult<List<JsonObject>> albumsById(List<int> ids) => shared.read(
    'album',
    asObjects,
    query: {
      'albumIds': [for (final id in ids) '$id'],
    },
  );

  ServiceResult<List<JsonObject>> tracks(int albumId) =>
      shared.read('track', asObjects, query: _ofAlbum(albumId));

  ServiceResult<ImportRelease> release(
    int releaseId, {
    required int albumId,
  }) async {
    final tracks = await shared.read(
      'track',
      (json) => readImportTracks(asObjects(json), albumId: albumId),
      query: {
        'albumReleaseId': ['$releaseId'],
      },
    );
    switch (tracks) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        return shared.read(
          'album/$albumId',
          (json) => readImportRelease(asObject(json), releaseId, value),
        );
    }
  }

  ServiceResult<List<JsonObject>> artistFiles(int artistId) =>
      shared.read('trackfile', asObjects, query: _ofArtist(artistId));

  ServiceResult<List<JsonObject>> albumFiles(int albumId) =>
      shared.read('trackfile', asObjects, query: _ofAlbum(albumId));

  ServiceResult<void> renamingAllowed() => shared.renamingAllowed(_renaming);

  ServiceResult<Command> rename(String command, JsonObject target) =>
      shared.startRename(_renaming, command, target);

  ServiceResult<List<JsonObject>> renamePreview(int artistId, {int? albumId}) =>
      shared.read('rename', asObjects, query: _ofFiles(artistId, albumId));

  ServiceResult<bool> scrubsAudioTags() => shared.read(
    'config/metadataprovider',
    (json) => switch (json) {
      {'scrubAudioTags': final bool scrubs} => scrubs,
      _ => throw const FormatException('No scrub setting'),
    },
  );

  ServiceResult<List<JsonObject>> retagPreview(int artistId, {int? albumId}) =>
      shared.read('retag', asObjects, query: _ofFiles(artistId, albumId));

  ServiceResult<List<JsonObject>> lookupArtists(String term) =>
      shared.read('artist/lookup', asObjects, query: _ofTerm(term));

  ServiceResult<List<JsonObject>> lookupAlbums(String term) =>
      shared.read('album/lookup', asObjects, query: _ofTerm(term));

  ServiceResult<List<JsonObject>> rootFolders() =>
      shared.read('rootfolder', asObjects);

  ServiceResult<JsonObject> systemStatus() =>
      shared.read('system/status', asObject);

  ServiceResult<List<JsonObject>> commands() =>
      shared.read('command', asObjects);

  ServiceResult<List<JsonObject>> scheduledTasks() =>
      shared.read('system/task', asObjects);

  ServiceResult<List<JsonObject>> updates() => shared.read('update', asObjects);

  ServiceResult<JsonObject> log({
    required String? level,
    required int page,
    required int pageSize,
  }) => shared.read(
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

  ServiceResult<List<JsonObject>> folders(String path) => shared.read(
    'filesystem',
    (json) => switch (asObject(json)['directories']) {
      final List<Object?> directories => [
        for (final directory in directories) asObject(directory),
      ],
      _ => throw const FormatException('Folders are missing'),
    },
    query: {
      'path': [path],
      'includeFiles': ['false'],
    },
  );

  ServiceResult<List<JsonObject>> importLists() =>
      shared.read('importlist', asObjects);

  ServiceResult<List<JsonObject>> qualityProfiles() =>
      shared.read('qualityprofile', asObjects);

  ServiceResult<List<JsonObject>> metadataProfiles() =>
      shared.read('metadataprofile', asObjects);

  ServiceResult<int> addArtist(JsonObject artist, {bool folderTaken = false}) =>
      _add(
        'artist',
        artist,
        existsCodes: {
          'ArtistExistsValidator',
          if (folderTaken) 'ArtistPathValidator',
        },
      );

  ServiceResult<int> addAlbum(JsonObject album) =>
      _add('album', album, existsCodes: const {'AlbumExistsValidator'});

  ServiceResult<List<QueueItem>> queue() =>
      shared.queue(query: _embedded, details: queueDetails, album: queueAlbum);

  ServiceResult<List<ServerOption>> options() => shared.options();

  ServiceResult<List<HistoryEvent>> artistHistory(int artistId) =>
      shared.itemHistory(
        'history/artist',
        query: {..._ofArtist(artistId), ..._embedded},
        images: embeddedAlbumImages,
      );

  ServiceResult<ResultPage<HistoryEvent>> allHistory({
    required int page,
    HistoryFilter filter = const HistoryFilter(),
  }) => shared.history(
    page: page,
    filter: {..._embedded, ..._historyQuery(filter)},
    images: embeddedAlbumImages,
  );

  ServiceResult<ResultPage<BlocklistEntry>> blocklistFiltered(
    BlocklistFilter filter, {
    required int page,
  }) async => switch (await shared.blocklist(page: page)) {
    Ok(:final value) => Ok(
      ResultPage(
        items: [
          for (final entry in value.items)
            if (filter.matches(entry)) entry,
        ],
        page: value.page,
        hasMore: value.hasMore,
        total: filter.isEmpty ? value.total : null,
      ),
    ),
    Err(:final error) => Err(error),
  };

  ServiceResult<HistoryChoices> historyChoices() async =>
      switch (await shared.importChoices()) {
        Err(:final error) => Err(error),
        Ok(value: final choices) => Ok(
          HistoryChoices(
            qualities: [
              for (final quality in choices.qualities)
                (id: quality.id, name: quality.name),
            ],
          ),
        ),
      };

  static const eventTypeIds = {
    HistoryEventType.grabbed: 1,
    HistoryEventType.imported: 3,
    HistoryEventType.failed: 4,
    HistoryEventType.deleted: 5,
    HistoryEventType.renamed: 6,
    HistoryEventType.retagged: 9,
    HistoryEventType.ignored: 10,
  };

  static Map<String, List<String>> _historyQuery(HistoryFilter filter) => {
    if (eventTypeIds[filter.eventType] case final id?) 'eventType': ['$id'],
    if (filter.qualities.isNotEmpty)
      'quality': [for (final id in filter.qualities) '$id'],
  };

  ServiceResult<ResultPage<HistoryEvent>> albumHistory(
    int albumId, {
    required int page,
  }) => shared.history(
    page: page,
    filter: {..._ofAlbum(albumId), ..._embedded},
    images: embeddedAlbumImages,
  );

  ServiceResult<void> monitorAlbums(List<int> ids, {required bool monitored}) =>
      _write(
        HttpMethod.put,
        'album/monitor',
        body: JsonBody({'albumIds': ids, 'monitored': monitored}),
      );

  ServiceResult<void> albumStudio(
    List<int> ids, {
    required String monitor,
    bool monitorArtists = false,
  }) => _write(
    HttpMethod.post,
    'albumstudio',
    body: JsonBody({
      'artist': [
        for (final id in ids) {'id': id, if (monitorArtists) 'monitored': true},
      ],
      'monitoringOptions': {'monitor': monitor},
    }),
    classify: (error) => switch (error.failure) {
      _ when ids.length == 1 && _saysNoSuchRecord(error) => const NotFound(),
      NotFound() => const ServerError(statusCode: 404),
      final failure => failure,
    },
  );

  ServiceResult<void> deleteArtists(
    List<int> ids, {
    required bool deleteFiles,
    required bool addImportListExclusion,
  }) => _write(
    HttpMethod.delete,
    'artist/editor',
    body: JsonBody({
      'artistIds': ids,
      'deleteFiles': deleteFiles,
      'addImportListExclusion': addImportListExclusion,
    }),
    classify: (error) => switch (error.failure) {
      NotFound() => const ServerError(statusCode: 404),
      final failure => failure,
    },
  );

  ServiceResult<List<ServerTask>> commandTasks() => shared.read(
    'command',
    (json) => [
      for (final record in asObjects(json))
        ServerTask(
          id: requireInt(record, 'id'),
          name: requireText(record, 'name'),
          label: optionalText(record, 'commandName'),
          status:
              CommandStatus.values.asNameMap()[optionalText(
                record,
                'status',
              )] ??
              CommandStatus.unknown,
          queued: optionalTime(record, 'queued'),
          started: optionalTime(record, 'started'),
        ),
    ],
  );

  ServiceResult<int> missingAlbumCount() => shared.read(
    'wanted/missing',
    (json) => requireInt(asObject(json), 'totalRecords'),
    query: {
      'page': ['1'],
      'pageSize': ['1'],
      'sortKey': ['releaseDate'],
      'sortDirection': ['descending'],
      'monitored': ['true'],
    },
  );

  ServiceResult<void> delete(
    String path, {
    required bool deleteFiles,
    required bool addImportListExclusion,
  }) => _write(
    HttpMethod.delete,
    path,
    query: {
      'deleteFiles': ['$deleteFiles'],
      'addImportListExclusion': ['$addImportListExclusion'],
    },
  );

  ServiceResult<void> deleteTrackFile(int id) =>
      _write(HttpMethod.delete, 'trackfile/$id');

  ServiceResult<List<JsonObject>> qualityDefinitions() =>
      shared.read('qualitydefinition', asObjects);

  ServiceResult<void> setTrackFileQuality(int id, JsonObject quality) => _write(
    HttpMethod.put,
    'trackfile/editor',
    body: JsonBody({
      'trackFileIds': [id],
      'quality': quality,
    }),
    classify: (error) => switch (error.failure) {
      _ when _saysNoSuchRecord(error) => const NotFound(),
      NotFound() => const ServerError(statusCode: 404),
      final failure => failure,
    },
  );

  ServiceResult<void> updateAlbum(int id, JsonObject album) =>
      _write(HttpMethod.put, 'album/$id', body: JsonBody(album));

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

  ServiceResult<int> _add(
    String path,
    JsonObject record, {
    required Set<String> existsCodes,
  }) async {
    final request = ServiceRequest(
      HttpMethod.post,
      '$_apiPath/$path',
      body: JsonBody(record),
    );
    switch (await _http.send(request)) {
      case Err(:final error):
        return Err(
          _refusedBy(error, existsCodes) ? const Conflict() : error.failure,
        );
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

  static const _embedded = {
    'includeArtist': ['true'],
    'includeAlbum': ['true'],
  };

  static Map<String, List<String>> _ofArtist(int id) => {
    'artistId': ['$id'],
  };

  static Map<String, List<String>> _ofAlbum(int id) => {
    'albumId': ['$id'],
  };

  static Map<String, List<String>> _ofFiles(int artistId, int? albumId) => {
    ..._ofArtist(artistId),
    if (albumId != null) ..._ofAlbum(albumId),
  };

  static Map<String, List<String>> _ofTerm(String term) => {
    'term': [term],
  };
}

bool _saysNoSuchRecord(HttpError error) {
  final response = error.response;
  return response != null &&
      response.statusCode == 500 &&
      response.text.contains('Expected query to return 1 rows but returned 0');
}

bool _refusedBy(HttpError error, Set<String> codes) {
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
        (refusal) =>
            refusal is JsonObject && codes.contains(refusal['errorCode']),
      );
}

ServarrRefs _refs(String instanceId, JsonObject record) {
  ItemRef? ref(MediaKind kind, Object? value) => switch (value) {
    final int id when id > 0 => ItemRef(
      instanceId: instanceId,
      kind: kind,
      remoteId: id,
    ),
    _ => null,
  };
  final albumId = switch (record['albumIds']) {
    [final only] => only,
    _ => record['albumId'],
  };
  return (
    item: ref(MediaKind.album, albumId),
    parent: ref(MediaKind.artist, record['artistId']),
  );
}

List<JsonObject>? unmonitoredRecords(List<int> bytes) {
  try {
    final json = jsonDecode(utf8.decode(bytes, allowMalformed: true));
    if (json is! List<Object?>) return null;
    final kept = <JsonObject>[];
    for (final record in json) {
      if (record is! Map<String, Object?>) return null;
      if (record['monitored'] != true) kept.add(record);
    }
    return kept;
  } on FormatException {
    return null;
  }
}

Map<String, int>? countAlbumTypes(List<int> bytes) {
  try {
    final json = jsonDecode(utf8.decode(bytes, allowMalformed: true));
    if (json is! List<Object?>) return null;
    final counts = <String, int>{};
    for (final record in json) {
      if (record is! Map<String, Object?>) return null;
      final type = switch (record['albumType']) {
        final String value when value.isNotEmpty => value,
        _ => 'Other',
      };
      counts[type] = (counts[type] ?? 0) + 1;
    }
    return counts;
  } on FormatException {
    return null;
  }
}
