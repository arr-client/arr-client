import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/radarr_module.dart';

import '../allow_list.dart';

const instanceId = 'i1';

Object? fixture(String name) =>
    jsonDecode(File('test/fixtures/7.0.3.10918/$name.json').readAsStringSync());

List<Map<String, Object?>> records(Object? list) =>
    (list! as List<Object?>).cast<Map<String, Object?>>().toList();

Map<String, Object?> recorded(String name, int id) =>
    records(fixture(name)).singleWhere((record) => record['id'] == id);

ItemRef movieRef(int id) =>
    ItemRef(instanceId: instanceId, kind: MediaKind.movie, remoteId: id);

ServiceResponse _response(int status, String body, String? type) =>
    ServiceResponse(
      statusCode: status,
      bytes: utf8.encode(body),
      headers: {
        if (type != null) 'content-type': [type],
      },
    );

Result<ServiceResponse, HttpError> jsonAnswer(Object? value) =>
    Ok(_response(200, jsonEncode(value), 'application/json; charset=utf-8'));

Result<ServiceResponse, HttpError> textAnswer(String body) =>
    Ok(_response(200, body, 'application/json; charset=utf-8'));

Result<ServiceResponse, HttpError> failedAnswer(
  ServiceFailure failure, {
  int? status,
}) => Err(
  HttpError(
    failure,
    response: status == null ? null : _response(status, '', null),
  ),
);

Object? namingFixture(String version, String name) => jsonDecode(
  File('test/fixtures/versions/$version/$name.json').readAsStringSync(),
);

class FakeRadarr implements ServiceHttpClient {
  List<Map<String, Object?>> movies = records(fixture('movie'));

  List<Map<String, Object?>> queue = [];

  Result<ServiceResponse, HttpError>? down;

  final answers = <String, Result<ServiceResponse, HttpError>>{};

  final requests = <ServiceRequest>[];

  static List<Map<String, Object?>> recordedQueue() =>
      records((fixture('queue')! as Map<String, Object?>)['records']);

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    return down ??
        answers[request.path] ??
        _answer(request) ??
        failedAnswer(const NotFound(), status: 404);
  }

  Result<ServiceResponse, HttpError>? _answer(ServiceRequest request) {
    final query = request.query;
    Set<int>? ids(String name) =>
        query[name]?.expand((value) => value.split(',')).map(int.parse).toSet();
    final movieId = ids('movieId');

    final path = request.path.replaceFirst('api/v3/', '');
    if (path.startsWith('movie/')) {
      final id = int.tryParse(path.substring('movie/'.length));
      final single = fixture('movie_1')! as Map<String, Object?>;
      for (final movie in movies) {
        if (movie['id'] == id) return jsonAnswer(id == 1 ? single : movie);
      }
      return null;
    }
    switch (path) {
      case 'movie':
        return jsonAnswer(movies);
      case 'moviefile':
        return jsonAnswer([
          for (final file in records(fixture('moviefile')))
            if (movieId?.contains(file['movieId']) ?? false) file,
        ]);
      case 'credit':
        return jsonAnswer(
          movieId!.contains(3) ? fixture('credit') : <Object>[],
        );
      case 'config/naming':
        return jsonAnswer(namingFixture('7.0.3.10918', 'naming_on'));
      case 'qualityprofile' || 'rootfolder' || 'tag':
        return jsonAnswer(fixture(path));
      case 'history/movie':
        final id = movieId!.single;
        return jsonAnswer(
          id == 1 || id == 4 ? fixture('history_movie_$id') : <Object>[],
        );
      case 'queue':
        final wanted = ids('movieIds');
        final matching = [
          for (final entry in queue)
            if (wanted == null || wanted.contains(entry['movieId'])) entry,
        ];
        final page = int.parse(query['page']?.single ?? '1');
        final size = int.parse(query['pageSize']?.single ?? '10');
        return jsonAnswer({
          'page': page,
          'pageSize': size,
          'totalRecords': matching.length,
          'records': matching.sublist(
            min((page - 1) * size, matching.length),
            min(page * size, matching.length),
          ),
        });
    }
    return null;
  }
}

class FakeCache implements CacheScope {
  static final listFetchedAt = DateTime.utc(2026, 1, 2, 3, 4, 5);

  DateTime? snapshotFetchedAt;

  final entries = <(MediaKind, int), CacheEntry>{};
  final _fetched = <(MediaKind, int?)>{};

  @override
  Future<CacheSnapshot?> read(MediaKind kind, {int? parentRemoteId}) async {
    if (!_fetched.contains((kind, parentRemoteId))) return null;
    final found = [
      for (final entry in entries.values)
        if (entry.kind == kind &&
            (parentRemoteId == null || entry.parentRemoteId == parentRemoteId))
          entry,
    ]..sort((a, b) => a.sortTitle.compareTo(b.sortTitle));
    return CacheSnapshot(
      entries: found,
      fetchedAt: snapshotFetchedAt ?? listFetchedAt,
    );
  }

  @override
  Future<CacheEntry?> entry(MediaKind kind, int remoteId) async =>
      entries[(kind, remoteId)];

  @override
  Future<void> replace(
    MediaKind kind,
    List<CacheEntry> entries, {
    int? parentRemoteId,
  }) async {
    this.entries.removeWhere(
      (_, entry) =>
          entry.kind == kind &&
          (parentRemoteId == null || entry.parentRemoteId == parentRemoteId),
    );
    for (final entry in entries) {
      expect(entry.kind, kind);
      await put(entry);
    }
    _fetched.add((kind, parentRemoteId));
  }

  @override
  Future<void> put(CacheEntry entry) async {
    expect(entry.instanceId, instanceId);
    final before = entries[(entry.kind, entry.remoteId)];
    entries[(entry.kind, entry.remoteId)] = entry;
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
    entries.remove((kind, remoteId));
    _removals.add(
      ItemRef(instanceId: instanceId, kind: kind, remoteId: remoteId),
    );
  }

  final _removals = StreamController<ItemRef>.broadcast();
  final _changes = StreamController<ItemRef>.broadcast();

  @override
  Stream<ItemRef> get changes => _changes.stream;

  @override
  Stream<ItemRef> get removals => _removals.stream;

  Cached<List<ServerOption>>? options;

  @override
  Future<Cached<List<ServerOption>>?> readOptions() async => options;

  @override
  Future<void> replaceOptions(List<ServerOption> options) async =>
      this.options = Cached(options, fetchedAt: listFetchedAt);

  final documents = <String, Cached<String>>{};

  @override
  Future<Cached<String>?> readDocument(String name) async => documents[name];

  @override
  Future<void> writeDocument(String name, String body) async =>
      documents[name] = Cached(body, fetchedAt: DateTime.now().toUtc());
}

class _FakeArtwork extends Fake implements ArtworkLoader {}

class _FakeNavigator extends Fake implements AppNavigator {}

class _SilentLogger implements Logger {
  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {}
}

class Harness {
  Harness([FakeRadarr? server, String? version])
    : server = server ?? FakeRadarr() {
    context = InstanceContext(
      instance: Instance(
        id: instanceId,
        profileId: 'p1',
        name: 'Home',
        serviceType: 'radarr',
        url: Uri.parse('http://server.test/radarr'),
        authKind: AuthKind.apiKey,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        detectedVersion: version,
      ),
      http: AllowListClient(allowList, this.server),
      artwork: _FakeArtwork(),
      navigator: _FakeNavigator(),
      cache: cache,
      logger: _SilentLogger(),
    );
  }

  final FakeRadarr server;
  final cache = FakeCache();
  late final InstanceContext context;

  LibraryProvider get library =>
      RadarrModule().capability<LibraryProvider>(context) ??
      (throw TestFailure('Radarr has no LibraryProvider'));

  HistoryProvider get history =>
      RadarrModule().capability<HistoryProvider>(context) ??
      (throw TestFailure('Radarr has no HistoryProvider'));
}

Future<T> succeed<T>(ServiceResult<T> operation) async =>
    switch (await operation) {
      Ok(:final value) => value,
      Err(:final error) => fail('Expected success, got $error'),
    };

Future<ServiceFailure> failureOf<T>(ServiceResult<T> operation) async =>
    switch (await operation) {
      Ok(:final value) => fail('Expected a failure, got $value'),
      Err(:final error) => error,
    };

Map<int, Movie> byId(List<LibraryItem> items) => {
  for (final item in items) item.ref.remoteId: item as Movie,
};
