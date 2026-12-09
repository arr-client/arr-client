import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:prowlarr/src/adapters/history.dart';
import 'package:prowlarr/src/adapters/setup.dart';
import 'package:servarr/servarr.dart';

import '../allow_list.dart';

const instanceId = 'i1';

Object? fixture(String name) =>
    jsonDecode(File('test/fixtures/3.1.0.5799/$name.json').readAsStringSync());

List<Map<String, Object?>> records(Object? list) =>
    (list! as List<Object?>).cast<Map<String, Object?>>().toList();

ServiceResponse response(int status, String body, {String? type}) =>
    ServiceResponse(
      statusCode: status,
      bytes: utf8.encode(body),
      headers: {
        if (type != null) 'content-type': [type],
      },
    );

const _jsonType = 'application/json; charset=utf-8';

Result<ServiceResponse, HttpError> textAnswer(String body) =>
    Ok(response(200, body, type: _jsonType));

Result<ServiceResponse, HttpError> jsonAnswer(Object? value) =>
    textAnswer(jsonEncode(value));

Result<ServiceResponse, HttpError> failedAnswer(
  ServiceFailure failure, {
  int? status,
  String body = '',
  String? type,
}) => Err(
  HttpError(
    failure,
    response: status == null ? null : response(status, body, type: type),
  ),
);

class FakeProwlarr implements ServiceHttpClient {
  FakeProwlarr() {
    for (final (route, name) in const [
      ('GET system/status', 'system_status'),
      ('GET health', 'health'),
      ('GET indexer', 'indexer'),
      ('GET indexer/categories', 'indexer_categories'),
      ('GET indexerstatus', 'indexerstatus'),
      ('GET search', 'search'),
      ('GET history', 'history'),
      ('GET applications', 'applications'),
      ('GET downloadclient', 'downloadclient'),
      ('GET tag/detail', 'tag_detail'),
      ('POST search', 'grab'),
    ]) {
      routes[route] = jsonAnswer(fixture(name));
    }
  }

  final routes = <String, Result<ServiceResponse, HttpError>>{};

  Result<ServiceResponse, HttpError>? down;

  final requests = <ServiceRequest>[];

  List<String> get sent => requests.map(asked).toList();

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    return down ??
        routes[asked(request)] ??
        failedAnswer(const NotFound(), status: 404);
  }
}

String asked(ServiceRequest request) =>
    '${request.method.name.toUpperCase()} '
    '${request.path.replaceFirst('api/v1/', '')}';

Object? sentBody(ServiceRequest request) =>
    jsonDecode(jsonEncode((request.body! as JsonBody).value));

class RecordingLogger implements Logger {
  final lines = <String>[];

  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) => lines.add('$message $error $stackTrace');
}

class UnusedCache implements CacheScope {
  final used = <String>[];
  final documents = <String, Cached<String>>{};
  Exception? documentFailure;

  @override
  Future<Cached<String>?> readDocument(String name) async {
    if (documentFailure case final failure?) throw failure;
    return documents[name];
  }

  @override
  Future<void> writeDocument(String name, String body) async {
    if (documentFailure case final failure?) throw failure;
    documents[name] = Cached(body, fetchedAt: DateTime.now().toUtc());
  }

  @override
  Object? noSuchMethod(Invocation invocation) {
    used.add('${invocation.memberName}');
    return super.noSuchMethod(invocation);
  }
}

class _FakeArtwork extends Fake implements ArtworkLoader {}

class _FakeNavigator extends Fake implements AppNavigator {}

class Harness {
  Harness({FakeProwlarr? server, ServiceHttpClient? wire, UnusedCache? cache})
    : server = server ?? FakeProwlarr(),
      cache = cache ?? UnusedCache() {
    context = InstanceContext(
      instance: Instance(
        id: instanceId,
        profileId: 'p1',
        name: 'Home',
        serviceType: 'prowlarr',
        url: Uri.parse('http://server.test/prowlarr'),
        authKind: AuthKind.apiKey,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
      http: AllowListClient(allowList, wire ?? this.server),
      artwork: _FakeArtwork(),
      navigator: _FakeNavigator(),
      cache: this.cache,
      logger: logger,
    );
  }

  final FakeProwlarr server;
  final UnusedCache cache;
  final logger = RecordingLogger();
  late final InstanceContext context;

  IndexerSearchProvider get indexers =>
      ProwlarrModule().capability<IndexerSearchProvider>(context) ??
      (throw TestFailure('Prowlarr has no IndexerSearchProvider'));

  ProwlarrHistory get history => ProwlarrHistory(
    ServarrClient(
      context.http,
      apiPath: 'api/v1',
      includeUnknownParameter: '',
      refs: (_) => (item: null, parent: null),
    ),
  );

  ProwlarrSetup get setup => ProwlarrSetup(
    ServarrClient(
      context.http,
      apiPath: 'api/v1',
      includeUnknownParameter: '',
      refs: (_) => (item: null, parent: null),
    ),
  );

  HealthProvider get health =>
      ProwlarrModule().capability<HealthProvider>(context) ??
      (throw TestFailure('Prowlarr has no HealthProvider'));
}

Future<T> succeed<T>(ServiceResult<T> operation) async =>
    switch (await operation) {
      Ok(:final value) => value,
      Err(:final error) => fail('Expected success, got $error'),
    };

Future<ServiceFailure> failureOf<T>(ServiceResult<T> operation) async =>
    switch (await operation) {
      Ok() => fail('Expected a failure'),
      Err(:final error) => error,
    };
