import 'dart:convert';

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/seerr_module.dart';

import '../allow_list.dart';
import 'support.dart';

const _code = '123456';
const _secret =
    'ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789';
const _session = 's%3AzqSession.zqSignature';
const _sessionCookie =
    'connect.sid=$_session; Path=/; Expires=Sat, 26 Dec 2026 22:06:52 GMT; '
    'HttpOnly; SameSite=Lax';
const _base = 'api/v1/auth/jellyfin/quickconnect';

QuickConnectHandler get _handler =>
    SeerrModule().sessionHandler! as QuickConnectHandler;

ServiceHttpClient _through(FakeSeerr http) => AllowListClient(allowList, http);

String _initiated({String code = _code, Object? secret = _secret}) =>
    jsonEncode({
      ...recorded('quickconnect_initiate'),
      'code': code,
      'secret': secret,
    });

Answer _answer(int status, String fixtureName, {Product? product}) =>
    answered(status, fixture(fixtureName, product ?? Product.seerr));

FakeSeerr _server({bool csrf = false}) => FakeSeerr(csrf: csrf)
  ..set('POST $_base/initiate', ok(_initiated()))
  ..set('GET $_base/check', ok(fixture('quickconnect_check_pending')))
  ..set(
    'POST $_base/authenticate',
    answered(
      200,
      fixture('quickconnect_authenticate'),
      cookies: const [_sessionCookie],
    ),
  );

QuickConnectCode get _given =>
    const QuickConnectCode(code: _code, secret: _secret);

T _ok<T>(Result<T, QuickConnectFailure> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final error) => fail('Expected success, got $error'),
};

QuickConnectFailure _failure<T>(Result<T, QuickConnectFailure> result) =>
    switch (result) {
      Ok() => fail('Expected a failure'),
      Err(:final error) => error,
    };

void main() {
  test('is offered by the handler of this module only as a capability', () {
    expect(SeerrModule().sessionHandler, isA<QuickConnectHandler>());
    expect(SeerrModule().descriptor.authKinds, contains(AuthKind.quickConnect));
  });

  group('start', () {
    test('posts nothing and reads the code and the secret', () async {
      final http = _server();

      final code = _ok(await _handler.start(_through(http)));

      expect(code.code, _code);
      expect(code.secret, _secret);
      expect(http.writes, hasLength(1));
      expect(http.writes.single.path, '$_base/initiate');
      expect(http.writes.single.body, isNull);
      expect(http.writes.single.query, isEmpty);
    });

    test('sends the CSRF token', () async {
      final http = _server(csrf: true);

      _ok(await _handler.start(_through(http)));

      final write = http.writes.single;
      expect(header(write, 'x-xsrf-token'), csrfToken);
      expect(cookiesOf(header(write, 'cookie'))['_csrf'], csrfSecret);
    });

    test('says a server without the route has no Quick Connect', () async {
      final http = FakeSeerr(product: Product.jellyseerr)
        ..set(
          'POST $_base/initiate',
          _answer(
            404,
            'quickconnect_initiate_missing',
            product: Product.jellyseerr,
          ),
        );

      expect(
        _failure(await _handler.start(_through(http))),
        isA<QuickConnectUnsupported>(),
      );
    });

    test('says a server without Jellyfin has no Quick Connect', () async {
      final http = _server()
        ..set(
          'POST $_base/initiate',
          answered(
            403,
            '{"message":"Quick Connect is only supported by Jellyfin."}',
          ),
        );

      expect(
        _failure(await _handler.start(_through(http))),
        isA<QuickConnectNotJellyfin>(),
      );
    });

    test('does not take another 403 for no Jellyfin', () async {
      final http = _server()
        ..set(
          'POST $_base/initiate',
          answered(403, '{"message":"Quick Connect is not available."}'),
        );

      expect(
        _failure(await _handler.start(_through(http))),
        isA<QuickConnectRefused>(),
      );
    });

    test(
      'says Quick Connect is off or Jellyfin out of reach on a 500',
      () async {
        final http = _server()
          ..set(
            'POST $_base/initiate',
            _answer(500, 'quickconnect_unavailable'),
          );

        expect(
          _failure(await _handler.start(_through(http))),
          isA<QuickConnectUnavailable>(),
        );
      },
    );

    test('reports a refused token as writes refused', () async {
      final http = _server()
        ..set('POST $_base/initiate', answered(403, csrfRefusal));

      final failure = _failure(await _handler.start(_through(http)));

      expect((failure as QuickConnectNetwork).failure, isA<WritesRefused>());
    });

    test('passes on a failure to reach the server', () async {
      final http = _server()
        ..set('POST $_base/initiate', unsent(const Unreachable()));

      final failure = _failure(await _handler.start(_through(http)));

      expect((failure as QuickConnectNetwork).failure, isA<Unreachable>());
    });

    test('does not take a secret that is no hex string', () async {
      for (final secret in <Object?>['not hex!', '', 'abc', 7, null]) {
        final http = _server()
          ..set('POST $_base/initiate', ok(_initiated(secret: secret)));

        expect(
          _failure(await _handler.start(_through(http))),
          isA<QuickConnectMalformed>(),
          reason: '$secret',
        );
      }
    });

    test('does not take an answer without a code', () async {
      for (final body in ['{}', '{"secret":"$_secret"}', '[]', '<html>']) {
        final http = _server()..set('POST $_base/initiate', ok(body));

        expect(
          _failure(await _handler.start(_through(http))),
          isA<QuickConnectMalformed>(),
          reason: body,
        );
      }
    });
  });

  group('isApproved', () {
    test('asks with the secret as the only parameter', () async {
      final http = _server();

      expect(_ok(await _handler.isApproved(_through(http), _given)), isFalse);

      final read = http.reads('auth/jellyfin/quickconnect/check').single;
      expect(read.query, {
        'secret': [_secret],
      });
      expect(http.writes, isEmpty);
    });

    test('reads an approval', () async {
      final http = _server()
        ..set('GET $_base/check', ok(fixture('quickconnect_check_approved')));

      expect(_ok(await _handler.isApproved(_through(http), _given)), isTrue);
    });

    test('takes the 404 for a code that has run out', () async {
      final http = _server()
        ..set('GET $_base/check', _answer(404, 'quickconnect_check_expired'));

      expect(
        _failure(await _handler.isApproved(_through(http), _given)),
        isA<QuickConnectExpired>(),
      );
    });

    test('takes a refused secret for an answer the app cannot use', () async {
      final http = _server()
        ..set('GET $_base/check', _answer(400, 'quickconnect_check_invalid'));

      expect(
        _failure(await _handler.isApproved(_through(http), _given)),
        isA<QuickConnectMalformed>(),
      );
    });

    test('passes on a server error and a lost connection', () async {
      for (final answer in [
        answered(500, '{"message":"x"}'),
        answered(502, ''),
        unsent(const Unreachable()),
      ]) {
        final http = _server()..set('GET $_base/check', answer);

        expect(
          _failure(await _handler.isApproved(_through(http), _given)),
          isA<QuickConnectNetwork>(),
        );
      }
    });

    test('does not take an answer without the flag', () async {
      for (final body in ['{}', '{"authenticated":"yes"}', '[]']) {
        final http = _server()..set('GET $_base/check', ok(body));

        expect(
          _failure(await _handler.isApproved(_through(http), _given)),
          isA<QuickConnectMalformed>(),
          reason: body,
        );
      }
    });
  });

  group('complete', () {
    test('sends the secret and nothing else, and keeps the session', () async {
      final http = _server();

      final session = _ok(await _handler.complete(_through(http), _given));

      expect(session, 'connect.sid=$_session');
      expect(http.writes.single.path, '$_base/authenticate');
      expect(sent(http.writes.single), {'secret': _secret});
    });

    test('sends the CSRF token, and keeps only the session', () async {
      final http = _server(csrf: true);

      final session = _ok(await _handler.complete(_through(http), _given));

      final write = http.writes.single;
      expect(header(write, 'x-xsrf-token'), csrfToken);
      expect(cookiesOf(session).keys, ['connect.sid']);
    });

    test('takes a refused account for a denial', () async {
      final http = _server()
        ..set(
          'POST $_base/authenticate',
          _answer(403, 'quickconnect_authenticate_denied'),
        );

      expect(
        _failure(await _handler.complete(_through(http), _given)),
        isA<QuickConnectDenied>(),
      );
    });

    test('does not take any other 403 for a denied account', () async {
      for (final body in [
        '{"message":"Quick Connect is not available during initial setup."}',
        '{"message":"Forbidden."}',
        '<html>',
        '{}',
      ]) {
        final http = _server()
          ..set('POST $_base/authenticate', answered(403, body));

        expect(
          _failure(await _handler.complete(_through(http), _given)),
          isA<QuickConnectRefused>(),
          reason: body,
        );
      }
    });

    test(
      'takes the Jellyfin-only 403 of the sign-in for no Jellyfin',
      () async {
        final http = _server()
          ..set(
            'POST $_base/authenticate',
            answered(
              403,
              '{"message":"Quick Connect is only supported by Jellyfin."}',
            ),
          );

        expect(
          _failure(await _handler.complete(_through(http), _given)),
          isA<QuickConnectNotJellyfin>(),
        );
      },
    );

    test('takes a code that is not approved any more for expired', () async {
      final http = _server()
        ..set(
          'POST $_base/authenticate',
          _answer(404, 'quickconnect_authenticate_not_approved'),
        );

      expect(
        _failure(await _handler.complete(_through(http), _given)),
        isA<QuickConnectExpired>(),
      );
    });

    test('reports a refused token as writes refused', () async {
      final http = _server()
        ..set('POST $_base/authenticate', answered(403, csrfRefusal));

      final failure = _failure(await _handler.complete(_through(http), _given));

      expect((failure as QuickConnectNetwork).failure, isA<WritesRefused>());
    });

    test('does not take an answer without a session', () async {
      final http = _server()
        ..set(
          'POST $_base/authenticate',
          ok(fixture('quickconnect_authenticate')),
        );

      expect(
        _failure(await _handler.complete(_through(http), _given)),
        isA<QuickConnectMalformed>(),
      );
    });

    test('passes on a failure that is no refusal', () async {
      final http = _server()
        ..set(
          'POST $_base/authenticate',
          answered(500, '{"message":"INVALID_CREDENTIALS"}'),
        );

      expect(
        _failure(await _handler.complete(_through(http), _given)),
        isA<QuickConnectNetwork>(),
      );
    });
  });

  group('whole sign-in', () {
    test(
      'shows the code, waits for the approval and returns the session',
      () async {
        final http = _server();
        final run = QuickConnectRun(
          handler: _handler,
          http: _through(http),
          interval: const Duration(milliseconds: 5),
        );
        final seen = <QuickConnectState>[];
        run.states.listen(seen.add);
        run.begin();
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(seen.single, isA<QuickConnectWaiting>());
        http.set(
          'GET $_base/check',
          ok(fixture('quickconnect_check_approved')),
        );
        await Future<void>.delayed(const Duration(milliseconds: 40));

        expect(
          (seen.last as QuickConnectSignedIn).session,
          'connect.sid=$_session',
        );
        expect(http.writes.map((request) => request.path), [
          '$_base/initiate',
          '$_base/authenticate',
        ]);
      },
    );

    test('sends the secret nowhere but the check and the sign-in', () async {
      final http = _server()
        ..set('GET $_base/check', ok(fixture('quickconnect_check_approved')));
      final run = QuickConnectRun(
        handler: _handler,
        http: _through(http),
        interval: const Duration(milliseconds: 5),
      )..begin();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      run.cancel();

      for (final request in http.requests) {
        final carries =
            request.query.values.any((values) => values.contains(_secret)) ||
            (request.body != null &&
                jsonEncode((request.body! as JsonBody).value)
                    .contains(_secret));
        expect(
          carries,
          request.path.endsWith('/check') ||
              request.path.endsWith('/authenticate'),
          reason: request.path,
        );
        expect(request.path.contains(_secret), isFalse);
        expect(
          request.headers.values.any((value) => value.contains(_secret)),
          isFalse,
        );
      }
    });
  });
}
