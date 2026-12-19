import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sonarr/sonarr_module.dart';

import '../allow_list.dart';

const instanceId = 'i1';

Object? _decode(String name) =>
    jsonDecode(File('test/fixtures/4.0.20.3014/$name.json').readAsStringSync());

List<Map<String, Object?>> records(String name) =>
    (_decode(name)! as List<Object?>).cast<Map<String, Object?>>();

Map<String, Object?> record(String name) =>
    _decode(name)! as Map<String, Object?>;

List<Map<String, Object?>> pageRecords(String name) =>
    ((_decode(name)! as Map<String, Object?>)['records']! as List<Object?>)
        .cast<Map<String, Object?>>();

Map<String, Object?> byId(List<Map<String, Object?>> list, int id) =>
    list.singleWhere((record) => record['id'] == id);

ItemRef seriesRef(int id) =>
    ItemRef(instanceId: instanceId, kind: MediaKind.series, remoteId: id);

ItemRef episodeRef(int id) =>
    ItemRef(instanceId: instanceId, kind: MediaKind.episode, remoteId: id);

const _monitorTypes = {
  'unknown',
  'all',
  'future',
  'missing',
  'existing',
  'firstSeason',
  'lastSeason',
  'latestSeason',
  'pilot',
  'recent',
  'monitorSpecials',
  'unmonitorSpecials',
  'none',
  'skip',
};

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
    409 => Conflict(_messages(body)),
    502 || 504 when write => const OutcomeUnknown(),
    _ => ServerError(statusCode: status),
  };
  return failure == null
      ? Ok(response)
      : Err(HttpError(failure, response: response));
}

class FakeSonarr implements ServiceHttpClient {
  final series = records('series');
  final episodes = <int, List<Map<String, Object?>>>{
    1: records('episode_1'),
    4: records('episode_4'),
  };
  final episodeFiles = <int, List<Map<String, Object?>>>{
    1: records('episodefile_1'),
  };
  final queue = pageRecords('queue');

  final history = records('history_series');
  final qualityProfiles = records('qualityprofile');
  final rootFolders = records('rootfolder');
  final tags = records('tag');

  final lookupResults = records('series_lookup');
  static const searchTerm = 'planet earth';

  final tvdbLookup = records('series_lookup_tvdb');

  static const addedId = 42;

  final addedPaths = <String>{};

  Result<ServiceResponse, HttpError>? addAnswer;

  final requests = <ServiceRequest>[];

  Result<ServiceResponse, HttpError>? always;

  final overrides = <String, Result<ServiceResponse, HttpError>>{};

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
    expect(request.path, startsWith('api/v3/'));
    final path = request.path.substring('api/v3/'.length);
    if (request.method != HttpMethod.get) {
      expect(
        (request.method, path),
        (HttpMethod.post, 'series'),
        reason: 'the only write tested',
      );
      expect(request.query, isEmpty);
      return always ?? addAnswer ?? _add(request.body);
    }
    return always ?? overrides[path] ?? _route(path, request.query);
  }

  Result<ServiceResponse, HttpError> _add(RequestBody? body) {
    expect(body, isA<JsonBody>());
    final sent = jsonDecode(
      jsonEncode((body! as JsonBody).value),
    ) as Map<String, Object?>;
    Result<ServiceResponse, HttpError> refuse(Object? json) =>
        _answer(400, jsonEncode(json), write: true);

    if (sent['addOptions'] case {'monitor': final String monitor}
        when !_monitorTypes.contains(monitor)) {
      return refuse({
        'title': 'One or more validation errors occurred.',
        'status': 400,
        'errors': {
          r'$.addOptions.monitor': ['The JSON value could not be converted.'],
        },
      });
    }
    if (series.any((s) => s['tvdbId'] == sent['tvdbId'])) {
      return refuse(records('series_add_exists'));
    }
    if (!rootFolders.any((f) => f['path'] == sent['rootFolderPath'])) {
      return refuse(records('series_add_bad_root'));
    }
    if (!qualityProfiles.any((p) => p['id'] == sent['qualityProfileId'])) {
      return refuse([
        {
          'propertyName': 'QualityProfileId',
          'errorMessage': 'Quality Profile does not exist',
          'errorCode': 'QualityProfileExistsValidator',
        },
      ]);
    }
    final folder = sent['path'];
    if (folder is String && addedPaths.contains(folder)) {
      return refuse(records('series_add_path_taken'));
    }
    final added = {
      ...record('series_add'),
      'tvdbId': sent['tvdbId'],
      'title': sent['title'],
      'id': addedId,
      'path': ?folder,
    };
    if (folder is String) {
      addedPaths.add(folder);
      for (final root in rootFolders) {
        (root['unmappedFolders'] as List<Object?>?)?.removeWhere(
          (f) => f is Map<String, Object?> && f['path'] == folder,
        );
      }
    }
    series.add(added);
    return _answer(201, jsonEncode(added), write: true);
  }

  Result<ServiceResponse, HttpError> _route(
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
    List<Map<String, Object?>> only(
      Iterable<Map<String, Object?>> list,
      Map<String, String> flags,
    ) => [
      for (final record in list)
        {
          for (final MapEntry(:key, :value) in record.entries)
            if (!flags.containsKey(key) || one(flags[key]!) == 'true')
              key: value,
        },
    ];

    const queueFlags = {'series': 'includeSeries', 'episode': 'includeEpisode'};
    const episodeFlags = {
      'series': 'includeSeries',
      'episodeFile': 'includeEpisodeFile',
      'images': 'includeImages',
    };
    final hasSeries = series.any((s) => s['id'] == number('seriesId'));
    final noSuchSeries = _json({'message': 'Series does not exist'}, 404);

    switch (path) {
      case 'series':
        return _json(series);
      case 'series/lookup':
        final term = one('term')!;
        if (term == 'tvdb:79257') return _json(tvdbLookup);
        if (RegExp(r'^tvdb:(\d+)$').firstMatch(term) case final match?) {
          final id = int.parse(match[1]!);
          return _json(lookupResults.where((r) => r['tvdbId'] == id).toList());
        }
        if (RegExp(r'^(imdb|tmdb):(\S+)$').firstMatch(term) case final match?) {
          final field = '${match[1]}Id';
          final wanted = match[1] == 'tmdb'
              ? int.tryParse(match[2]!)
              : match[2];
          return _json(lookupResults.where((r) => r[field] == wanted).toList());
        }
        if (term == searchTerm) return _json(lookupResults);
        final name = term
            .replaceAll(RegExp(r'\s*\(\d{4}\)$'), '')
            .toLowerCase();
        return _json(
          lookupResults
              .where((r) => '${r['title']}'.toLowerCase() == name)
              .toList(),
        );
      case 'episode':
        final all = episodes.values.expand((list) => list);
        if (numbers('episodeIds') case final ids?) {
          final found = all.where((e) => ids.contains(e['id'])).toList();
          return found.length == ids.length
              ? _json(only(found, episodeFlags))
              : _json({
                  'message':
                      'Expected query to return ${ids.length} rows but '
                      'returned ${found.length}',
                }, 500);
        }
        final season = number('seasonNumber');
        return _json(
          only(
            (episodes[number('seriesId')] ?? const []).where(
              (e) => season == null || e['seasonNumber'] == season,
            ),
            episodeFlags,
          ),
        );
      case 'episodefile':
        if (numbers('episodeFileIds') case final ids?) {
          return _json([
            for (final file in episodeFiles.values.expand((list) => list))
              if (ids.contains(file['id'])) file,
          ]);
        }
        if (!hasSeries) return noSuchSeries;
        return _json(episodeFiles[number('seriesId')] ?? const <Object>[]);
      case 'queue':
        return _page(
          only(queue, queueFlags),
          page: number('page') ?? 1,
          pageSize: number('pageSize') ?? 10,
        );
      case 'queue/details':
        final ids = numbers('episodeIds');
        final seriesId = number('seriesId');
        return _json(
          only(
            queue.where(
              (item) =>
                  (seriesId == null || item['seriesId'] == seriesId) &&
                  (ids == null || ids.contains(item['episodeId'])),
            ),
            queueFlags,
          ),
        );
      case 'history':
        final episodeId = number('episodeId');
        final matches = only(
          history.where(
            (e) => episodeId == null || e['episodeId'] == episodeId,
          ),
          queueFlags,
        );
        return _page(
          one('sortDirection') == 'ascending'
              ? matches.reversed.toList()
              : matches,
          page: number('page') ?? 1,
          pageSize: number('pageSize') ?? 10,
        );
      case 'history/series':
        if (!hasSeries) return noSuchSeries;
        final season = number('seasonNumber');
        final ofSeason = {
          for (final e
              in episodes[number('seriesId')] ?? <Map<String, Object?>>[])
            if (e['seasonNumber'] == season) e['id'],
        };
        return _json(
          only(
            history.where(
              (e) =>
                  e['seriesId'] == number('seriesId') &&
                  (season == null || ofSeason.contains(e['episodeId'])),
            ),
            queueFlags,
          ),
        );
      case 'config/naming':
        return _answer(200, jsonEncode(record('naming_on')));
      case 'qualityprofile':
        return _json(qualityProfiles);
      case 'rootfolder':
        return _json(rootFolders);
      case 'tag':
        return _json(tags);
    }
    if (RegExp(r'^series/(\d+)$').firstMatch(path) case final match?) {
      final id = int.parse(match[1]!);
      final found = series.where((s) => s['id'] == id);
      return found.isEmpty
          ? _json({'title': 'Not Found', 'status': 404}, 404)
          : _json(found.single);
    }
    return _json({'message': 'NotFound'}, 404);
  }

  Result<ServiceResponse, HttpError> _json(Object? json, [int status = 200]) =>
      _answer(status, jsonEncode(json));

  Result<ServiceResponse, HttpError> _page(
    List<Map<String, Object?>> all, {
    required int page,
    required int pageSize,
  }) => _json({
    'page': page,
    'pageSize': pageSize,
    'totalRecords': all.length,
    'records': all.sublist(
      min((page - 1) * pageSize, all.length),
      min(page * pageSize, all.length),
    ),
  });
}

class FakeCache implements CacheScope {
  final _entries = <(MediaKind, int), CacheEntry>{};
  final _fetches = <(MediaKind, int?), DateTime>{};

  static const _children = {MediaKind.series: MediaKind.episode};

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
    _entries.removeWhere(
      (key, entry) => key.$1 == child && entry.parentRemoteId == remoteId,
    );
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

class MemorySeen implements SeenScope {
  final marks = <int, SeenMark>{};

  @override
  Future<SeenMark?> read(int seriesId) async => marks[seriesId];

  @override
  Future<void> mark(int seriesId, SeenMark mark) async =>
      marks[seriesId] = mark;
}

class Harness {
  Harness({
    FakeSonarr? server,
    FakeCache? cache,
    ArtworkLoader? artwork,
    AppNavigator? navigator,
    this.seen,
    this.episodeColumns,
    String? version,
  }) : server = server ?? FakeSonarr(),
       cache = cache ?? FakeCache() {
    context = InstanceContext(
      instance: Instance(
        id: instanceId,
        profileId: 'p1',
        name: 'Home',
        serviceType: 'sonarr',
        url: Uri.parse('http://server.test/sonarr'),
        authKind: AuthKind.apiKey,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        detectedVersion: version,
      ),
      http: AllowListClient(allowList, this.server),
      artwork: artwork ?? _FakeArtwork(),
      navigator: navigator ?? _FakeNavigator(),
      cache: this.cache,
      logger: _FakeLogger(),
      seen: seen,
      episodeColumns: episodeColumns,
    );
  }

  final FakeSonarr server;
  final FakeCache cache;
  final SeenScope? seen;
  final EpisodeColumnsScope? episodeColumns;

  late final InstanceContext context;

  LibraryProvider get library => _capability<LibraryProvider>();

  HistoryProvider get history => _capability<HistoryProvider>();

  LookupProvider get lookup => _capability<LookupProvider>();

  QueueProvider get queue => _capability<QueueProvider>();

  CalendarProvider get calendar => _capability<CalendarProvider>();

  WantedProvider get wanted => _capability<WantedProvider>();

  HealthProvider get health => _capability<HealthProvider>();

  CommandProvider get commands => _capability<CommandProvider>();

  ReleaseProvider get releases => _capability<ReleaseProvider>();

  T _capability<T extends Capability>() {
    final found = SonarrModule().capability<T>(context);
    expect(found, isNotNull, reason: 'Sonarr provides $T');
    return found!;
  }
}

Future<T> ok<T>(ServiceResult<T> result) async => switch (await result) {
  Ok(:final value) => value,
  Err(:final error) => fail('failed with ${error.runtimeType}'),
};

Future<ServiceFailure> failureOf<T>(ServiceResult<T> result) async =>
    switch (await result) {
      Ok() => fail('succeeded'),
      Err(:final error) => error,
    };
