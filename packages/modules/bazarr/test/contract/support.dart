import 'dart:convert';
import 'dart:io';

import 'package:bazarr/bazarr_module.dart';
import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';

const instanceId = 'i1';

const clientLimit = Duration(seconds: 30);

const versions = ['1.5.0', '1.6.2'];

const latest = '1.6.2';

String recorded(String name, [String version = latest]) =>
    File('test/fixtures/$version/$name.json').readAsStringSync();

Map<String, Object?> fixture(String name, [String version = latest]) =>
    jsonDecode(recorded(name, version)) as Map<String, Object?>;

List<Map<String, Object?>> records(String name, [String version = latest]) =>
    (fixture(name, version)['data']! as List<Object?>)
        .cast<Map<String, Object?>>()
        .toList();

ServiceResponse response(int status, String body, {String? type}) =>
    ServiceResponse(
      statusCode: status,
      bytes: utf8.encode(body),
      headers: {
        if (type != null) 'content-type': [type],
      },
    );

const _jsonType = 'application/json';

Result<ServiceResponse, HttpError> textAnswer(String body) =>
    Ok(response(200, body, type: _jsonType));

Result<ServiceResponse, HttpError> jsonAnswer(Object? value) =>
    textAnswer(jsonEncode(value));

Result<ServiceResponse, HttpError> noContent() =>
    Ok(response(204, '', type: _jsonType));

Result<ServiceResponse, HttpError> failedAnswer(
  ServiceFailure failure, {
  int? status,
  String body = '',
  String? type = _jsonType,
}) => Err(
  HttpError(
    failure,
    response: status == null ? null : response(status, body, type: type),
  ),
);

class FakeBazarr implements ServiceHttpClient {
  FakeBazarr([String version = latest]) {
    for (final (route, name) in const [
      ('GET system/status', 'system_status'),
      ('GET series', 'series'),
      ('GET movies', 'movies'),
      ('GET episodes', 'episodes_series_1'),
      ('GET episodes/wanted', 'episodes_wanted'),
      ('GET movies/wanted', 'movies_wanted'),
      ('GET episodes/history', 'episodes_history'),
      ('GET movies/history', 'movies_history'),
      ('GET providers/episodes', 'providers_episodes'),
      ('GET providers/movies', 'providers_movies'),
    ]) {
      routes[route] = jsonAnswer(fixture(name, version));
    }
    for (final frame in const ['week', 'month']) {
      routes['GET history/stats?$frame'] = textAnswer(
        recorded('history_stats_$frame', version),
      );
    }
    routes['GET system/languages/profiles'] = textAnswer(recorded('profiles'));
    routes['GET system/languages'] = textAnswer(
      recorded('system_languages', version),
    );
    for (final (route, name) in const [
      ('GET episodes/blacklist', 'episodes_blacklist'),
      ('GET movies/blacklist', 'movies_blacklist'),
    ]) {
      routes[route] = jsonAnswer(fixture(name));
    }
    for (final route in const [
      'PATCH episodes/subtitles',
      'PATCH movies/subtitles',
      'POST episodes/subtitles',
      'POST movies/subtitles',
      'DELETE episodes/subtitles',
      'DELETE movies/subtitles',
      'POST providers/episodes',
      'POST providers/movies',
      'PATCH subtitles',
    ]) {
      routes[route] = noContent();
    }
  }

  final routes = <String, Result<ServiceResponse, HttpError>>{};

  Result<ServiceResponse, HttpError>? down;

  Duration answersAfter = Duration.zero;

  final requests = <ServiceRequest>[];

  List<String> get sent => requests.map(asked).toList();

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    if (answersAfter > (request.timeout ?? clientLimit)) {
      return failedAnswer(const OutcomeUnknown());
    }
    final frame = request.query['timeFrame']?.single;
    return down ??
        routes['${asked(request)}?$frame'] ??
        routes[asked(request)] ??
        failedAnswer(const NotFound(), status: 404);
  }
}

String asked(ServiceRequest request) =>
    '${request.method.name.toUpperCase()} '
    '${request.path.replaceFirst('api/', '')}';

Map<String, String> queryOf(ServiceRequest request) => {
  for (final MapEntry(:key, :value) in request.query.entries) key: value.single,
};

Map<String, String> formOf(ServiceRequest request) =>
    (request.body! as FormBody).fields;

MultipartBody multipartOf(ServiceRequest request) =>
    request.body! as MultipartBody;

class _SilentLogger implements Logger {
  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {}
}

class FakeArtwork implements ArtworkLoader {
  ImageProvider<Object>? Function(MediaImage image)? pictures;

  final asked = <MediaImage>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    return pictures?.call(image);
  }
}

class _FakeNavigator extends Fake implements AppNavigator {}

class FakeCache extends Fake implements CacheScope {
  final documents = <String, Cached<String>>{};

  Exception? documentFailure;

  final used = <String>[];

  @override
  Future<Cached<String>?> readDocument(String name) async {
    used.add('read $name');
    if (documentFailure case final failure?) throw failure;
    return documents[name];
  }

  @override
  Future<void> writeDocument(String name, String body) async {
    used.add('write $name');
    if (documentFailure case final failure?) throw failure;
    documents[name] = Cached(body, fetchedAt: DateTime.now().toUtc());
  }
}

class Harness {
  Harness([
    String version = latest,
    FakeBazarr? server,
    FakeCache? cache,
    FileChooser? files,
  ]) : server = server ?? FakeBazarr(version),
       cache = cache ?? FakeCache() {
    context = InstanceContext(
      instance: Instance(
        id: instanceId,
        profileId: 'p1',
        name: 'Home',
        serviceType: 'bazarr',
        url: Uri.parse('http://server.test/bazarr'),
        authKind: AuthKind.apiKey,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
      http: AllowListClient(allowList, this.server),
      artwork: artwork,
      navigator: _FakeNavigator(),
      cache: this.cache,
      files: files,
      logger: _SilentLogger(),
    );
  }

  final FakeBazarr server;
  final FakeCache cache;
  final artwork = FakeArtwork();
  late final InstanceContext context;

  SubtitleProvider get subtitles =>
      BazarrModule().capability<SubtitleProvider>(context) ??
      (throw TestFailure('Bazarr has no SubtitleProvider'));
}

String tag(SubtitleLanguage language) =>
    '${language.code}${language.forced ? ':forced' : ''}'
    '${language.hi ? ':hi' : ''}';

String wireTag(Object? wire) {
  final language = wire! as Map<String, Object?>;
  return '${language['code2']}${language['forced'] == true ? ':forced' : ''}'
      '${language['hi'] == true ? ':hi' : ''}';
}

List<String> wireTags(Object? list) =>
    (list! as List<Object?>).map(wireTag).toList();

Future<T> succeed<T>(ServiceResult<T> operation) async =>
    switch (await operation) {
      Ok(:final value) => value,
      Err(:final error) => fail('Expected success, got $error'),
    };

Future<void> accepted(ServiceResult<void> operation) async {
  final result = await operation;
  if (result case Err(:final error)) fail('Expected success, got $error');
}

Future<ServiceFailure> failureOf<T>(ServiceResult<T> operation) async =>
    switch (await operation) {
      Ok() => fail('Expected a failure'),
      Err(:final error) => error,
    };
