import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';

const versions = ['4.4.5', '5.1.4', '5.3.1'];

String fixture(String version, String name) =>
    File('test/fixtures/$version/$name').readAsStringSync().trimRight();

Map<String, Object?> maindata(
  String version, [
  String name = 'maindata_full.json',
]) => jsonDecode(fixture(version, name)) as Map<String, Object?>;

Map<String, Map<String, Object?>> torrents(String version) => {
  for (final MapEntry(:key, :value)
      in (maindata(version)['torrents']! as Map<String, Object?>).entries)
    key: value! as Map<String, Object?>,
};

const setCookies = {
  '4.4.5': 'SID=zqSession445; HttpOnly; path=/; SameSite=Strict',
  '5.1.4': 'SID=zqSession514; HttpOnly; SameSite=Strict; path=/',
  '5.3.1':
      'QBT_SID_8080=zqSession531; HttpOnly; SameSite=Lax; '
      'expires=Thu, 26-Nov-2026 14:42:45 GMT; path=/',
};

const loginPage = '''
<!DOCTYPE html>
<html lang="en">
<head><meta charset="utf-8"><title>Sign in</title></head>
<body>
<h1>Sign in to continue</h1>
<form method="post" action="/login">
<label>User name <input name="username"></label>
<label>Password <input name="password" type="password"></label>
<button type="submit">Sign in</button>
</form>
</body>
</html>
''';

const textType = 'text/plain; charset=UTF-8';

ServiceResponse response(
  int statusCode,
  String body, {
  String? type = textType,
  List<String> cookies = const [],
}) => ServiceResponse(
  statusCode: statusCode,
  bytes: utf8.encode(body),
  headers: {
    if (type != null && body.isNotEmpty) 'content-type': [type],
    if (cookies.isNotEmpty) 'set-cookie': cookies,
  },
);

typedef Answer = Result<ServiceResponse, HttpError>;

Answer ok(String body, {String? type = textType}) =>
    Ok(response(200, body, type: type));

Answer json(Object? value) => ok(jsonEncode(value), type: 'application/json');

Answer error(
  ServiceFailure failure, {
  int? status,
  String body = '',
  String? type = textType,
}) => Err(
  HttpError(
    failure,
    response: status == null ? null : response(status, body, type: type),
  ),
);

class FakeHttp implements ServiceHttpClient {
  FakeHttp(this.answer);

  FakeHttp.always(Answer answer) : this((_) => answer);

  FakeHttp.server(String version, {String? appVersion, Answer? maindataAnswer})
    : this(
        (request) => switch (request.path) {
          'api/v2/app/version' => ok(
            appVersion ?? fixture(version, 'app_version.txt'),
          ),
          'api/v2/app/webapiVersion' => ok(
            fixture(version, 'app_webapi_version.txt'),
          ),
          'api/v2/sync/maindata' =>
            maindataAnswer ??
                ok(
                  fixture(version, 'maindata_full.json'),
                  type: 'application/json',
                ),
          _ => error(const NotFound(), status: 404, body: 'Not Found'),
        },
      );

  final Answer Function(ServiceRequest request) answer;
  final requests = <ServiceRequest>[];

  @override
  Future<Answer> send(ServiceRequest request) async {
    requests.add(request);
    return answer(request);
  }
}

class _FakeArtwork extends Fake implements ArtworkLoader {}

class _FakeNavigator extends Fake implements AppNavigator {}

class FakeCache extends Fake implements CacheScope {
  final documents = <String, Cached<String>>{};

  @override
  Future<Cached<String>?> readDocument(String name) async => documents[name];

  @override
  Future<void> writeDocument(String name, String body) async {
    documents[name] = Cached(body, fetchedAt: DateTime.now().toUtc());
  }
}

class _SilentLogger implements Logger {
  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {}
}

InstanceContext context(
  ServiceHttpClient http, {
  AuthKind authKind = AuthKind.userPassword,
  Instance? instance,
  SessionAuthenticator? session,
  CacheScope? cache,
}) => InstanceContext(
  instance:
      instance ??
      Instance(
        id: 'i1',
        profileId: 'p1',
        name: 'Downloads',
        serviceType: 'qbittorrent',
        url: Uri.parse('http://server.test/qbittorrent'),
        authKind: authKind,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
  http: AllowListClient(allowList, http),
  artwork: _FakeArtwork(),
  navigator: _FakeNavigator(),
  cache: cache ?? FakeCache(),
  logger: _SilentLogger(),
  session: session,
);

void expectNoOrigin(ServiceRequest request) {
  final names = {for (final name in request.headers.keys) name.toLowerCase()};
  expect(names, isNot(contains('origin')), reason: request.path);
  expect(names, isNot(contains('referer')), reason: request.path);
}

T valueOf<T>(Result<T, ServiceFailure> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final error) => fail('Expected success, got $error'),
};

ServiceFailure failureOf<T>(Result<T, ServiceFailure> result) =>
    switch (result) {
      Ok(:final value) => fail('Expected a failure, got $value'),
      Err(:final error) => error,
    };

final Matcher isAuthFailedWithHint = isA<AuthFailed>().having(
  (failure) => failure.hint,
  'hint',
  isNotNull,
);

final Matcher isUnauthorized = anyOf(isA<HostRejected>(), isAuthFailedWithHint);
