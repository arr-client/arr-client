import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/seerr_module.dart';
import 'package:seerr/src/api/csrf.dart';

import 'support.dart';

Credential _account(Map<String, Object?> login) => Credential(
  username: (login['username'] ?? login['email'])! as String,
  password: login['password']! as String,
);

Future<HttpServer> _standIn(String version) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    final response = request.response;
    response.headers.contentType = ContentType.json;
    switch (request.uri.path) {
      case '/api/v1/status':
        response.write(jsonEncode({'version': version}));
      case '/api/v1/auth/me':
        response.write(jsonEncode({'id': 1, 'permissions': 2}));
      case '/api/v1/settings/public':
        response.write(jsonEncode({'movie4kEnabled': false}));
      default:
        response.statusCode = 404;
    }
    await response.close();
  });
  return server;
}

String _text<T>(Result<T, QuickConnectFailure> result) => switch (result) {
  Ok(:final value) => 'ok: $value',
  Err(:final error) => 'refused: ${error.runtimeType}',
};

void main() {
  late Config config;
  late Round round;

  setUpAll(() {
    if (enabled) config = Config.load();
  });

  setUp(() async {
    if (enabled) round = await Round.start(config);
  });

  group('connect', skip: phaseOff('connect'), () {
    test('probe with the API key, a wrong key and each sign-in', () async {
      final key = await round.open(
        'key',
        AuthKind.apiKey,
        Credential(apiKey: config.text('apiKey')),
      );
      await key.probe();

      final wrongKey = await round.open(
        'wrong-key',
        AuthKind.apiKey,
        const Credential(apiKey: 'AAAAAAAAAAAAAAAAAAAAAAAA'),
      );
      await wrongKey.probe();
      round.note(
        'wrong-key',
        'latched',
        'latched after the failed probe: ${await wrongKey.latched()}',
      );

      final local = await round.open(
        'local',
        AuthKind.userPassword,
        _account(config.map('local')),
      );
      await local.probe();
      await local.probe();

      final wrongLocal = await round.open(
        'wrong-local',
        AuthKind.userPassword,
        Credential(
          username: config.map('local')['email']! as String,
          password: 'not-the-password',
        ),
      );
      await wrongLocal.probe();
      round.note(
        'wrong-local',
        'latched',
        'latched after the failed probe: ${await wrongLocal.latched()}',
      );

      final jellyfin = await round.open(
        'jellyfin-admin',
        AuthKind.mediaServerAccount,
        _account(config.map('admin')),
      );
      await jellyfin.probe();

      final member = await round.open(
        'jellyfin-member',
        AuthKind.mediaServerAccount,
        _account(config.map('member')),
      );
      await member.probe();

      final wrongJellyfin = await round.open(
        'wrong-jellyfin',
        AuthKind.mediaServerAccount,
        Credential(
          username: config.map('admin')['username']! as String,
          password: 'not-the-password',
        ),
      );
      await wrongJellyfin.probe();
      round.note(
        'wrong-jellyfin',
        'latched',
        'latched after the failed probe: ${await wrongJellyfin.latched()}',
      );

      final wrongKind = await round.open(
        'jellyfin-account-as-local',
        AuthKind.userPassword,
        _account(config.map('admin')),
      );
      await wrongKind.probe();

      final localAsJellyfin = await round.open(
        'local-account-as-jellyfin',
        AuthKind.mediaServerAccount,
        Credential(
          username: config.map('local')['email']! as String,
          password: config.map('local')['password']! as String,
        ),
      );
      await localAsJellyfin.probe();
    });

    test('probe of an Overseerr whose setup was never finished', () async {
      if (!config.label.startsWith('overseerr')) return;
      final seat = await round.open(
        'overseerr',
        AuthKind.apiKey,
        Credential(apiKey: config.text('apiKey')),
      );
      await seat.probe();
      final plain = await round.open(
        'overseerr-user',
        AuthKind.userPassword,
        const Credential(username: 'nobody@example.invalid', password: 'x'),
      );
      await plain.probe();
    });

    test('probe of addresses that are not this service', () async {
      final closed = await round.open(
        'closed-port',
        AuthKind.apiKey,
        const Credential(apiKey: 'k'),
        url: Uri.parse('http://127.0.0.1:9'),
      );
      await closed.probe();

      final radarr = await round.open(
        'radarr-address',
        AuthKind.apiKey,
        Credential(apiKey: config.map('radarr')['key']! as String),
        url: Uri.parse(config.map('radarr')['base']! as String),
      );
      await radarr.probe();

      final path = await round.open(
        'sub-path',
        AuthKind.apiKey,
        Credential(apiKey: config.text('apiKey')),
        url: config.url.replace(path: '/seerr'),
      );
      await path.probe();
    });

    for (final version in ['1.33.2', '1.34.0', '2.0.0', '3.0.0', '9.9.9']) {
      test('probe of a stand-in that answers $version', () async {
        final server = await _standIn(version);
        addTearDown(() => server.close(force: true));
        final seat = await round.open(
          'stand-in-$version',
          AuthKind.apiKey,
          const Credential(apiKey: 'k'),
          url: Uri.parse('http://127.0.0.1:${server.port}'),
        );
        await seat.probe();
      });
    }

    test('the status read with and without the quiet parameter', () async {
      final seat = await round.open(
        'status',
        AuthKind.apiKey,
        Credential(apiKey: config.text('apiKey')),
      );
      final context = seat.context;
      for (final quiet in [true, false, true, false, true, false]) {
        final clock = Stopwatch()..start();
        final answer = await context.http.send(
          ServiceRequest(
            HttpMethod.get,
            'api/v1/status',
            query: quiet
                ? const {
                    'checkUpdateAvailable': ['false'],
                  }
                : const {},
          ),
        );
        final body = switch (answer) {
          Ok(:final value) => value.text,
          Err() => 'refused',
        };
        round.note(
          'status',
          quiet ? 'quiet' : 'plain',
          '${clock.elapsedMilliseconds} ms $body',
        );
      }
    });

    test('a session that the server ended', () async {
      final seat = await round.open(
        'ended',
        AuthKind.mediaServerAccount,
        _account(config.map('member')),
      );
      await seat.probe();
      final http = seat.context.http;
      final headers = switch (await csrfHeaders(http, 'auth/me')) {
        Ok(:final value) => value,
        Err() => fail('no csrf'),
      };
      final out = await http.send(
        ServiceRequest(HttpMethod.post, 'api/v1/auth/logout', headers: headers),
      );
      round.note(
        'ended',
        'logout',
        out is Ok ? 'the server ended the session' : 'refused',
      );
      final after = await seat.provider<RequestProvider>().session();
      round.note(
        'ended',
        'session read after the server ended it',
        show(after, (s) => '${s.id} "${s.name}"'),
      );
      round.note('ended', 'latched', 'latched: ${await seat.latched()}');
    });

    test('Quick Connect switched off in Jellyfin', () async {
      final jellyfin = config.text('jellyfin');
      final client = HttpClient();
      Future<Map<String, Object?>> configuration(
        String token, [
        Map<String, Object?>? write,
      ]) async {
        final request = write == null
            ? await client.getUrl(Uri.parse('$jellyfin/System/Configuration'))
            : await client.postUrl(Uri.parse('$jellyfin/System/Configuration'));
        request.headers.set('X-Emby-Token', token);
        if (write != null) {
          request.headers.contentType = ContentType.json;
          request.write(jsonEncode(write));
        }
        final response = await request.close();
        final body = await utf8.decodeStream(response);
        return body.isEmpty ? {} : jsonDecode(body) as Map<String, Object?>;
      }

      final login = await client.postUrl(
        Uri.parse('$jellyfin/Users/AuthenticateByName'),
      );
      login.headers
        ..contentType = ContentType.json
        ..set(
          'X-Emby-Authorization',
          'MediaBrowser Client="round", Device="round", '
              'DeviceId="round", Version="1"',
        );
      login.write(
        jsonEncode({
          'Username': config.map('admin')['username'],
          'Pw': config.map('admin')['password'],
        }),
      );
      final answered = jsonDecode(await utf8.decodeStream(await login.close()));
      final token =
          (answered as Map<String, Object?>)['AccessToken']! as String;
      final current = await configuration(token);
      await configuration(token, {...current, 'QuickConnectAvailable': false});
      addTearDown(() async {
        await configuration(token, {...current, 'QuickConnectAvailable': true});
        client.close(force: true);
      });
      final started = await const SeerrSessionHandlerAccess().start(
        round.bare('quick-connect-off'),
      );
      round.note('quick-connect-off', 'initiate', _text(started));
    });

    test('Quick Connect, with the server and with the code approved', () async {
      final jellyfin = config.text('jellyfin');
      Future<String> token() async {
        final client = HttpClient();
        try {
          final request = await client.postUrl(
            Uri.parse('$jellyfin/Users/AuthenticateByName'),
          );
          request.headers
            ..contentType = ContentType.json
            ..set(
              'X-Emby-Authorization',
              'MediaBrowser Client="round", Device="round", '
                  'DeviceId="round", Version="1"',
            );
          request.write(
            jsonEncode({
              'Username': config.map('admin')['username'],
              'Pw': config.map('admin')['password'],
            }),
          );
          final response = await request.close();
          final body = jsonDecode(await utf8.decodeStream(response));
          return (body as Map<String, Object?>)['AccessToken']! as String;
        } finally {
          client.close(force: true);
        }
      }

      Future<int> authorise(String code) async {
        final client = HttpClient();
        try {
          final request = await client.postUrl(
            Uri.parse('$jellyfin/QuickConnect/Authorize?code=$code'),
          );
          request.headers.set('X-Emby-Token', await token());
          final response = await request.close();
          await response.drain<void>();
          return response.statusCode;
        } finally {
          client.close(force: true);
        }
      }

      final http = round.bare('quick-connect');
      const handler = SeerrSessionHandlerAccess();
      final started = await handler.start(http);
      round.note(
        'quick-connect',
        'initiate',
        started is Ok ? 'a code and a secret were issued' : _text(started),
      );
      if (started is! Ok<QuickConnectCode, QuickConnectFailure>) return;
      final code = started.value;

      final before = await handler.isApproved(http, code);
      round.note('quick-connect', 'check before', _text(before));

      final authorised = await authorise(code.code);
      round.note('quick-connect', 'jellyfin authorised', '$authorised');

      final after = await handler.isApproved(http, code);
      round.note('quick-connect', 'check after', _text(after));

      final done = await handler.complete(http, code);
      round.note(
        'quick-connect',
        'authenticate',
        done is Ok ? 'cookie issued' : _text(done),
      );
      expect(done, isA<Ok<String, QuickConnectFailure>>());
      final cookie = (done as Ok<String, QuickConnectFailure>).value;

      final signed = await round.open(
        'quick-connect-session',
        AuthKind.quickConnect,
        Credential(sessionCookie: cookie),
      );
      await signed.probe();

      final unknown = await handler.isApproved(
        http,
        const QuickConnectCode(code: '000000', secret: 'abcdef0123456789'),
      );
      round.note('quick-connect', 'check unknown secret', _text(unknown));

      final again = await handler.complete(http, code);
      round.note(
        'quick-connect',
        'authenticate again',
        again is Ok ? 'cookie issued again' : _text(again),
      );
    });
  });
}

class SeerrSessionHandlerAccess {
  const SeerrSessionHandlerAccess();

  Future<Result<QuickConnectCode, QuickConnectFailure>> start(
    ServiceHttpClient http,
  ) => _handler.start(http);

  Future<Result<bool, QuickConnectFailure>> isApproved(
    ServiceHttpClient http,
    QuickConnectCode code,
  ) => _handler.isApproved(http, code);

  Future<Result<String, QuickConnectFailure>> complete(
    ServiceHttpClient http,
    QuickConnectCode code,
  ) => _handler.complete(http, code);

  QuickConnectHandler get _handler =>
      SeerrModule().sessionHandler! as QuickConnectHandler;
}
