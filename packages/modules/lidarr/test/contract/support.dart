import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/lidarr_module.dart';
import 'package:lidarr/src/adapters/files.dart';
import 'package:lidarr/src/api/lidarr_api.dart';

import '../allow_list.dart';

const instanceId = 'i1';

const recordedVersion = '3.1.6.5079';

Object? _decode(String name) => jsonDecode(
  File('test/fixtures/$recordedVersion/$name.json').readAsStringSync(),
);

List<Map<String, Object?>> records(String name) =>
    (_decode(name)! as List<Object?>).cast<Map<String, Object?>>();

Map<String, Object?> record(String name) =>
    _decode(name)! as Map<String, Object?>;

List<Map<String, Object?>> pageRecords(String name) =>
    (record(name)['records']! as List<Object?>).cast<Map<String, Object?>>();

Map<String, Object?> byId(List<Map<String, Object?>> list, int id) =>
    list.singleWhere((record) => record['id'] == id);

ItemRef artistRef(int id) =>
    ItemRef(instanceId: instanceId, kind: MediaKind.artist, remoteId: id);

ItemRef albumRef(int id) =>
    ItemRef(instanceId: instanceId, kind: MediaKind.album, remoteId: id);

ItemRef trackRef(int id) =>
    ItemRef(instanceId: instanceId, kind: MediaKind.track, remoteId: id);

MediaTarget artist([int id = 1]) => MediaTarget(artistRef(id));

MediaTarget album([int id = 1]) => MediaTarget(albumRef(id));

MediaTarget track([int id = 1]) => MediaTarget(trackRef(id));

const movie = MediaTarget(
  ItemRef(instanceId: instanceId, kind: MediaKind.movie, remoteId: 1),
);

const elsewhere = ItemRef(
  instanceId: 'i2',
  kind: MediaKind.artist,
  remoteId: 1,
);

class _NoPermission implements LocalNetworkPermission {
  @override
  Future<LocalNetworkPermissionState> status(String host) async =>
      LocalNetworkPermissionState.notRequired;

  @override
  Future<LocalNetworkPermissionState> request(String host) => status(host);
}

Future<Result<ServiceResponse, HttpError>> refusedAsRecorded(
  String fixture,
) async {
  final body = File('test/fixtures/$recordedVersion/$fixture.json')
      .readAsBytesSync();
  final overrides = HttpOverrides.current;
  HttpOverrides.global = null;
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    await request.drain<void>();
    request.response
      ..statusCode = 400
      ..headers.contentType = ContentType.json
      ..add(body);
    await request.response.close();
  });
  final client = InstanceHttpClient(
    settings: () async => ConnectionSettings(
      url: Uri.parse('http://${server.address.address}:${server.port}'),
      authKind: AuthKind.apiKey,
      credential: const Credential(apiKey: 'zq-key-0123456789'),
    ),
    apiKeyHeader: const ApiKeyHeader('X-Api-Key'),
    log: DiagnosticLog(),
    localNetwork: _NoPermission(),
  );
  try {
    return await client.send(
      ServiceRequest(HttpMethod.put, 'api/v1/trackfile/editor'),
    );
  } finally {
    client.close();
    await server.close(force: true);
    HttpOverrides.global = overrides;
  }
}

List<String> _messages(String body) {
  final Object? json;
  try {
    json = jsonDecode(body);
  } on FormatException {
    return const [];
  }
  return [
    if (json is List<Object?>)
      for (final entry in json)
        if (entry case {'errorMessage': final String message}) message,
    if (json case {'message': final String message}) message,
  ];
}

Result<ServiceResponse, HttpError> _answer(
  int status,
  String body, {
  String contentType = 'application/json; charset=utf-8',
  bool write = false,
}) {
  final response = ServiceResponse(
    statusCode: status,
    headers: {
      'content-type': [contentType],
    },
    bytes: Uint8List.fromList(utf8.encode(body)),
  );
  final failure = switch (status) {
    >= 200 && < 300 when contentType.startsWith('text/html') =>
      const ProxyInterception(),
    >= 200 && < 300 => null,
    400 || 422 => Validation(_messages(body)),
    401 => const AuthFailed(),
    403 => const Forbidden(),
    404 => const NotFound(),
    409 => const Conflict(),
    502 || 504 when write => const OutcomeUnknown(),
    _ => ServerError(statusCode: status),
  };
  return failure == null
      ? Ok(response)
      : Err(HttpError(failure, response: response));
}

const commandFixtures = {
  'AlbumSearch': 'manage_command_search_album',
  'ArtistSearch': 'manage_command_search_artist',
  'RefreshArtist': 'manage_command_refresh_artist',
  'RefreshAlbum': 'manage_command_refresh_album',
  'RescanFolders': 'manage_command_rescan',
  'ManualImport': 'activity_command_manualimport',
  'RssSync': 'library_command_rss_sync',
  'MissingAlbumSearch': 'library_command_missing_search',
  'RenameArtist': 'rename_command_artist',
  'RenameFiles': 'rename_command_files',
  'RetagFiles': 'retag_command_files',
};

class FakeLidarr implements ServiceHttpClient {
  final artists = records('artist');
  final albums = [...records('album_artist_1'), ...records('album_artist_2')];
  final tracks = [...records('track_album_1'), ...records('track_album_2')];
  final trackFiles = [
    ...records('trackfile_album_1'),
    ...records('trackfile_album_2'),
  ];
  final queue = pageRecords('activity_queue');

  List<Map<String, Object?>> renames = [];

  List<Map<String, Object?>> retags = [];

  final history = pageRecords('activity_history');

  final historySince = records('activity_history_since');
  final blocklist = pageRecords('activity_blocklist');
  final calendar = records('overview_calendar');
  final wantedMissing = pageRecords('overview_wanted_missing');
  final wantedCutoff = pageRecords('overview_wanted_cutoff');
  final qualityProfiles = records('qualityprofile');
  final metadataProfiles = records('metadataprofile');
  final rootFolders = records('rootfolder');
  final tags = records('tag');
  List<Map<String, Object?>> health = records('overview_health');
  List<Map<String, Object?>> diskSpace = records('overview_diskspace');
  List<Map<String, Object?>> manualImport = records('activity_manualimport');
  List<Map<String, Object?>> reprocessed = records(
    'activity_manualimport_reprocess',
  );

  final artistLookup = records('artist_lookup');
  final albumLookup = records('album_lookup');
  static const searchTerm = 'portishead';

  final artistsById = [
    ...records('artist_lookup_existing'),
    ...records('artist_lookup_new'),
  ];
  final albumsById = records('album_lookup_new');

  Map<String, Object?> command = record('manage_command_status');

  List<Map<String, Object?>> commandList = [];

  static const addedId = 42;

  final requests = <ServiceRequest>[];

  Result<ServiceResponse, HttpError>? always;

  Result<ServiceResponse, HttpError>? writeAnswer;

  Result<ServiceResponse, HttpError>? commandAnswer;

  final overrides = <String, Result<ServiceResponse, HttpError>>{};

  Completer<void>? rereadGate;

  void goOffline() => always = const Err(HttpError(Unreachable()));

  Iterable<ServiceRequest> get writes =>
      requests.where((request) => request.method != HttpMethod.get);

  static Result<ServiceResponse, HttpError> body(
    String body, {
    int status = 200,
    String contentType = 'application/json; charset=utf-8',
    bool write = false,
  }) => _answer(status, body, contentType: contentType, write: write);

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    expect(request.path, startsWith('api/v1/'));
    if (rereadGate case final gate? when request.method == HttpMethod.get) {
      await gate.future;
    }
    final path = request.path.substring('api/v1/'.length);
    if (path == 'command' && request.method == HttpMethod.post) {
      if (commandAnswer case final answer?) return answer;
    }
    if (request.method != HttpMethod.get) {
      return always ?? writeAnswer ?? _written(request, path);
    }
    return always ?? overrides[path] ?? _read(path, request.query);
  }

  Result<ServiceResponse, HttpError> _written(
    ServiceRequest request,
    String path,
  ) {
    Result<ServiceResponse, HttpError> ok(String body, [int status = 200]) =>
        _answer(status, body, write: true);

    switch ((request.method, path)) {
      case (HttpMethod.post, 'artist'):
        return _add(
          request,
          artists,
          field: 'foreignArtistId',
          added: 'artist_add',
          exists: 'artist_add_exists',
        );
      case (HttpMethod.post, 'album'):
        return _add(
          request,
          albums,
          field: 'foreignAlbumId',
          added: 'album_add',
          exists: 'album_add_exists',
        );
      case (HttpMethod.post, 'command'):
        final sent = sentBody(request)! as Map<String, Object?>;
        final name = sent['name'];
        final wholeLibrary =
            name == 'RefreshArtist' && !sent.containsKey('artistIds');
        return ok(
          jsonEncode(
            record(
              wholeLibrary
                  ? 'library_command_refresh_all'
                  : commandFixtures[name]!,
            ),
          ),
          201,
        );
      case (HttpMethod.post, 'release'):
        return ok(jsonEncode(sentBody(request)));
      case (HttpMethod.post, 'manualimport'):
        final paths = {
          for (final file in sentBody(request)! as List<Object?>)
            (file! as Map<String, Object?>)['path'],
        };
        return ok(
          jsonEncode([
            for (final file in reprocessed)
              if (paths.contains(file['path'])) file,
          ]),
          202,
        );
      case (HttpMethod.post, 'albumstudio'):
        return ok(
          File('test/fixtures/$recordedVersion/albumstudio_accepted.json')
              .readAsStringSync(),
          202,
        );
      case (HttpMethod.put, 'trackfile/editor'):
        return ok(
          File('test/fixtures/$recordedVersion/trackfile_editor_accepted.json')
              .readAsStringSync(),
          202,
        );
      case (HttpMethod.put, 'artist/editor'):
        return ok(
          File('test/fixtures/$recordedVersion/editor_accepted.json')
              .readAsStringSync(),
          202,
        );
      case (HttpMethod.put, 'album/monitor'):
        return ok(jsonEncode(records('manage_album_monitor')), 202);
      case (HttpMethod.delete, 'artist/editor'):
        return ok(
          File('test/fixtures/$recordedVersion/delete_editor_accepted.json')
              .readAsStringSync(),
        );
      case (HttpMethod.delete, 'queue/bulk' || 'blocklist/bulk'):
        return ok('{}');
    }
    final known = switch (request.method) {
      HttpMethod.put => RegExp(r'^(artist|album)/\d+$'),
      HttpMethod.delete => RegExp(
        r'^(artist|album|trackfile|queue|blocklist)/\d+$',
      ),
      HttpMethod.post => RegExp(r'^(queue/grab|history/failed)/\d+$'),
      _ => null,
    };
    if (known == null || !known.hasMatch(path)) {
      fail('not a write of the module: ${request.method.name} $path');
    }
    return ok('', request.method == HttpMethod.put ? 202 : 200);
  }

  Result<ServiceResponse, HttpError> _add(
    ServiceRequest request,
    List<Map<String, Object?>> held, {
    required String field,
    required String added,
    required String exists,
  }) {
    final sent = sentBody(request)! as Map<String, Object?>;
    if (held.any((item) => item[field] == sent[field])) {
      return _answer(400, jsonEncode(records(exists)), write: true);
    }
    return _answer(
      201,
      jsonEncode({...record(added), field: sent[field], 'id': addedId}),
      write: true,
    );
  }

  Result<ServiceResponse, HttpError> _read(
    String path,
    Map<String, List<String>> query,
  ) {
    String? one(String name) => query[name]?.single;
    int? number(String name) => switch (one(name)) {
      final value? => int.parse(value),
      null => null,
    };
    Set<int>? numbers(String name) =>
        query[name]?.expand((value) => value.split(',')).map(int.parse).toSet();
    List<Map<String, Object?>> asked(Iterable<Map<String, Object?>> list) => [
      for (final record in list)
        {
          for (final MapEntry(:key, :value) in record.entries)
            if (!const {'artist', 'album'}.contains(key) ||
                one(key == 'artist' ? 'includeArtist' : 'includeAlbum') ==
                    'true')
              key: value,
        },
    ];
    bool has(List<Map<String, Object?>> list, int? id) =>
        list.any((item) => item['id'] == id);
    final missing = _json({'message': 'NotFound'}, 404);

    List<Map<String, Object?>> events(List<Map<String, Object?>> all) {
      final types = numbers('eventType');
      final qualities = numbers('quality');
      return [
        for (final event in all)
          if ((types == null ||
                  types.contains(eventNumber(event['eventType']))) &&
              (qualities == null ||
                  qualities.contains(
                    ((event['quality']! as Map<String, Object?>)['quality']!
                        as Map<String, Object?>)['id'],
                  )))
            event,
      ];
    }

    switch (path) {
      case 'artist':
        final foreign = one('mbId');
        return _json([
          for (final artist in artists)
            if (foreign == null || artist['foreignArtistId'] == foreign) artist,
        ]);
      case 'album':
        final ids = numbers('albumIds');
        final artistId = number('artistId');
        final foreign = one('foreignAlbumId');
        return _json([
          for (final album in albums)
            if ((artistId == null || album['artistId'] == artistId) &&
                (ids == null || ids.contains(album['id'])) &&
                (foreign == null || album['foreignAlbumId'] == foreign))
              album,
        ]);
      case 'track':
        final ids = numbers('trackIds');
        final albumId = number('albumId');
        final artistId = number('artistId');
        return _json([
          for (final track in tracks)
            if ((albumId == null || track['albumId'] == albumId) &&
                (artistId == null || track['artistId'] == artistId) &&
                (ids == null || ids.contains(track['id'])))
              track,
        ]);
      case 'trackfile':
        final ids = numbers('trackFileIds');
        final albumId = number('albumId');
        final artistId = number('artistId');
        if (albumId != null && !has(albums, albumId)) return missing;
        if (artistId != null && !has(artists, artistId)) return missing;
        return _json([
          for (final file in trackFiles)
            if ((albumId == null || file['albumId'] == albumId) &&
                (artistId == null || file['artistId'] == artistId) &&
                (ids == null || ids.contains(file['id'])))
              file,
        ]);
      case 'rename' || 'retag':
        final artistId = number('artistId');
        final albumId = number('albumId');
        if (artistId == null || !has(artists, artistId)) return missing;
        return _json([
          for (final item in path == 'rename' ? renames : retags)
            if (item['artistId'] == artistId &&
                (albumId == null || item['albumId'] == albumId))
              item,
        ]);
      case 'artist/lookup':
        return _lookup(one('term')!, artistLookup, artistsById, 'Artist');
      case 'album/lookup':
        return _lookup(one('term')!, albumLookup, albumsById, 'Album');
      case 'queue':
        return _page(
          asked(
            queue.where(
              (item) =>
                  one('includeUnknownArtistItems') == 'true' ||
                  item['artistId'] != null,
            ),
          ),
          query,
        );
      case 'queue/details':
        final ids = numbers('albumIds');
        final artistId = number('artistId');
        return _json(
          asked(
            queue.where(
              (item) =>
                  (artistId == null || item['artistId'] == artistId) &&
                  (ids == null || ids.contains(item['albumId'])),
            ),
          ),
        );
      case 'history':
        final albumId = number('albumId');
        final matches = asked(
          events(history)
              .where((e) => albumId == null || e['albumId'] == albumId),
        );
        return _page(
          one('sortDirection') == 'ascending'
              ? matches.reversed.toList()
              : matches,
          query,
        );
      case 'history/since':
        final since = DateTime.parse(one('date')!);
        return _json(
          asked(
            events(historySince).where(
              (e) => !DateTime.parse(e['date']! as String).isBefore(since),
            ),
          ),
        );
      case 'history/artist':
        final artistId = number('artistId');
        final albumId = number('albumId');
        if (!has(artists, artistId)) return missing;
        return _json(
          asked(
            history.where(
              (e) =>
                  e['artistId'] == artistId &&
                  (albumId == null || e['albumId'] == albumId),
            ),
          ),
        );
      case 'blocklist':
        return _page(blocklist, query);
      case 'calendar':
        return _json(
          asked(
            calendar.where(
              (a) =>
                  one('unmonitored') == 'true' ||
                  a['monitored'] == true &&
                      (a['artist']! as Map<String, Object?>)['monitored'] ==
                          true,
            ),
          ),
        );
      case 'wanted/missing':
        return _page(asked(wantedMissing), query);
      case 'wanted/cutoff':
        return _page(asked(wantedCutoff), query);
      case 'release':
        return _json(
          records(
            query.containsKey('albumId')
                ? 'manage_releases_album'
                : 'manage_releases',
          ),
        );
      case 'manualimport':
        return _json(manualImport);
      case 'qualitydefinition':
        return _json(records('qualitydefinition'));
      case 'config/metadataprovider':
        return _answer(200, jsonEncode(record('metadataprovider_scrub_off')));
      case 'config/naming':
        return _answer(200, jsonEncode(record('naming_on')));
      case 'qualityprofile':
        return _json(qualityProfiles);
      case 'metadataprofile':
        return _json(metadataProfiles);
      case 'rootfolder':
        return _json(rootFolders);
      case 'tag':
        return _json(tags);
      case 'health':
        return _json(health);
      case 'diskspace':
        return _json(diskSpace);
      case 'system/status':
        return _json(record('system_status'));
    }
    if (path == 'command/${command['id']}') return _json(command);
    if (path == 'command') return _json(commandList);
    if (RegExp(r'^(artist|album)/(\d+)$').firstMatch(path) case final match?) {
      final held = match[1] == 'artist' ? artists : albums;
      final found = held.where((item) => item['id'] == int.parse(match[2]!));
      return found.isEmpty ? missing : _json(found.single);
    }
    return missing;
  }

  Result<ServiceResponse, HttpError> _lookup(
    String term,
    List<Map<String, Object?>> searched,
    List<Map<String, Object?>> byForeignId,
    String kind,
  ) {
    if (term == searchTerm) return _json(searched);
    return _json(
      [
        for (final item in [...byForeignId, ...searched])
          if (term == 'lidarr:${item['foreign${kind}Id']}') item,
      ].take(1).toList(),
    );
  }

  Result<ServiceResponse, HttpError> _json(Object? json, [int status = 200]) =>
      _answer(status, jsonEncode(json));

  Result<ServiceResponse, HttpError> _page(
    List<Map<String, Object?>> all,
    Map<String, List<String>> query,
  ) {
    final page = int.parse(query['page']?.single ?? '1');
    final pageSize = int.parse(query['pageSize']?.single ?? '10');
    return _json({
      'page': page,
      'pageSize': pageSize,
      'totalRecords': all.length,
      'records': all.sublist(
        min((page - 1) * pageSize, all.length),
        min(page * pageSize, all.length),
      ),
    });
  }
}

int eventNumber(Object? word) => const [
  'unknown',
  'grabbed',
  'artistFolderImported',
  'trackFileImported',
  'downloadFailed',
  'trackFileDeleted',
  'trackFileRenamed',
  'albumImportIncomplete',
  'downloadImported',
  'trackFileRetagged',
  'downloadIgnored',
].indexOf(word! as String);

class FakeCache implements CacheScope {
  final _entries = <(MediaKind, int), CacheEntry>{};
  final _fetches = <(MediaKind, int?), DateTime>{};

  static const _children = {
    MediaKind.artist: MediaKind.album,
    MediaKind.album: MediaKind.track,
  };

  @override
  Future<CacheSnapshot?> read(MediaKind kind, {int? parentRemoteId}) async {
    final fetchedAt = _fetches[(kind, parentRemoteId)];
    if (fetchedAt == null) return null;
    final entries =
        [
          for (final entry in _entries.values)
            if (entry.kind == kind &&
                (parentRemoteId == null ||
                    entry.parentRemoteId == parentRemoteId))
              entry,
        ]..sort((a, b) {
          final byTitle = a.sortTitle.compareTo(b.sortTitle);
          return byTitle != 0 ? byTitle : a.remoteId.compareTo(b.remoteId);
        });
    return CacheSnapshot(entries: entries, fetchedAt: fetchedAt);
  }

  @override
  Future<CacheEntry?> entry(MediaKind kind, int remoteId) async =>
      _entries[(kind, remoteId)];

  @override
  Future<void> replace(
    MediaKind kind,
    List<CacheEntry> entries, {
    int? parentRemoteId,
  }) async {
    for (final entry in entries) {
      _check(entry);
      expect(entry.kind, kind);
      if (parentRemoteId != null) {
        expect(entry.parentRemoteId, parentRemoteId);
      }
    }
    final kept = {for (final entry in entries) entry.remoteId};
    final gone = [
      for (final entry in _entries.values)
        if (entry.kind == kind &&
            (parentRemoteId == null ||
                entry.parentRemoteId == parentRemoteId) &&
            !kept.contains(entry.remoteId))
          entry.remoteId,
    ];
    for (final id in gone) {
      _drop(kind, id);
    }
    for (final entry in entries) {
      _entries[(kind, entry.remoteId)] = entry;
    }
    final now = DateTime.now().toUtc();
    if (parentRemoteId == null) {
      _fetches.removeWhere((key, _) => key.$1 == kind);
    }
    _fetches[(kind, parentRemoteId)] = now;
  }

  @override
  Future<void> put(CacheEntry entry) async {
    _check(entry);
    final before = _entries[(entry.kind, entry.remoteId)];
    _entries[(entry.kind, entry.remoteId)] = entry;
    if (before == null ||
        before.rawJson != entry.rawJson ||
        before.state != entry.state ||
        before.monitored != entry.monitored) {
      _changes.add(
        ItemRef(
          instanceId: instanceId,
          kind: entry.kind,
          remoteId: entry.remoteId,
        ),
      );
    }
  }

  @override
  Future<void> remove(MediaKind kind, int remoteId) async {
    _drop(kind, remoteId);
    _removals.add(
      ItemRef(instanceId: instanceId, kind: kind, remoteId: remoteId),
    );
  }

  void _drop(MediaKind kind, int remoteId) {
    _entries.remove((kind, remoteId));
    final child = _children[kind];
    if (child == null) return;
    _fetches.remove((child, remoteId));
    final under = [
      for (final entry in _entries.values)
        if (entry.kind == child && entry.parentRemoteId == remoteId)
          entry.remoteId,
    ];
    for (final id in under) {
      _drop(child, id);
    }
  }

  final _removals = StreamController<ItemRef>.broadcast();
  final _changes = StreamController<ItemRef>.broadcast();

  @override
  Stream<ItemRef> get changes => _changes.stream;

  @override
  Stream<ItemRef> get removals => _removals.stream;

  Cached<List<ServerOption>>? _options;

  @override
  Future<Cached<List<ServerOption>>?> readOptions() async => _options;

  @override
  Future<void> replaceOptions(List<ServerOption> options) async =>
      _options = Cached(options, fetchedAt: DateTime.now().toUtc());

  final documents = <String, Cached<String>>{};

  @override
  Future<Cached<String>?> readDocument(String name) async => documents[name];

  @override
  Future<void> writeDocument(String name, String body) async =>
      documents[name] = Cached(body, fetchedAt: DateTime.now().toUtc());

  void _check(CacheEntry entry) => expect(entry.instanceId, instanceId);
}

class _FakeArtwork extends Fake implements ArtworkLoader {}

class _FakeNavigator extends Fake implements AppNavigator {}

class _FakeLogger implements Logger {
  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {}
}

class Harness {
  Harness({
    FakeLidarr? server,
    ArtworkLoader? artwork,
    AppNavigator? navigator,
    CoversLayoutScope? albumsLayout,
    String? version = recordedVersion,
  }) : server = server ?? FakeLidarr() {
    context = InstanceContext(
      instance: Instance(
        id: instanceId,
        profileId: 'p1',
        name: 'Home',
        serviceType: 'lidarr',
        url: Uri.parse('http://server.test/lidarr'),
        authKind: AuthKind.apiKey,
        detectedVersion: version,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
      http: AllowListClient(allowList, this.server),
      artwork: artwork ?? _FakeArtwork(),
      navigator: navigator ?? _FakeNavigator(),
      cache: cache,
      logger: _FakeLogger(),
      albumsLayout: albumsLayout,
    );
  }

  final FakeLidarr server;
  final cache = FakeCache();

  late final InstanceContext context;

  LibraryProvider get library => _capability<LibraryProvider>();

  HistoryProvider get history => _capability<HistoryProvider>();

  LookupProvider get lookup => _capability<LookupProvider>();

  QueueProvider get queue => _capability<QueueProvider>();

  CalendarProvider get calendar => _capability<CalendarProvider>();

  WantedProvider get wanted => _capability<WantedProvider>();

  LidarrFiles get files => LidarrFiles(LidarrApi(context));

  HealthProvider get health => _capability<HealthProvider>();

  CommandProvider get commands => _capability<CommandProvider>();

  ReleaseProvider get releases => _capability<ReleaseProvider>();

  List<String> get asked => [
    for (final request in server.requests)
      '${request.method.name} ${request.path}',
  ];

  T _capability<T extends Capability>() {
    final found = LidarrModule().capability<T>(context);
    expect(found, isNotNull, reason: 'Lidarr provides $T');
    return found!;
  }
}

String line(HttpMethod method, String path) => '${method.name} api/v1/$path';

Object? sentBody(ServiceRequest request) =>
    jsonDecode(jsonEncode((request.body! as JsonBody).value));

Future<T> ok<T>(ServiceResult<T> result) async => switch (await result) {
  Ok(:final value) => value,
  Err(:final error) => fail('failed with ${error.runtimeType}'),
};

Future<ServiceFailure> failureOf<T>(ServiceResult<T> result) async =>
    switch (await result) {
      Ok() => fail('succeeded'),
      Err(:final error) => error,
    };

Future<void> expectProgrammingError(Future<Object?> Function() call) =>
    expectLater(Future.sync(call), throwsArgumentError);

const stalledEntry = 1716249509;

const failedImportEntry = 2038052647;

const otherAlbumEntry = 248323084;

void keepQueue(FakeLidarr server, Set<int> ids) =>
    server.queue.removeWhere((entry) => !ids.contains(entry['id']));

void makeHealthy(Map<String, Object?> entry) {
  entry['status'] = 'downloading';
  entry['errorMessage'] = null;
  entry['trackedDownloadStatus'] = 'ok';
  entry['trackedDownloadState'] = 'downloading';
  entry['statusMessages'] = <Object?>[];
}

String writtenDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}T00:00:00Z';

final writeFailures = <String, (Result<ServiceResponse, HttpError>, Type)>{
  'an unreachable server': (const Err(HttpError(Unreachable())), Unreachable),
  'a rejected key': (FakeLidarr.body('', status: 401), AuthFailed),
  'a refusal': (FakeLidarr.body('', status: 403), Forbidden),
  'a server error': (
    FakeLidarr.body('{"message":"Example"}', status: 500),
    ServerError,
  ),
  'an unknown outcome': (
    const Err(HttpError(OutcomeUnknown())),
    OutcomeUnknown,
  ),
};
