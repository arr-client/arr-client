library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _invalidHostname =
    '<!DOCTYPE HTML PUBLIC "-//W3C//DTD HTML 4.01//EN"'
    '"http://www.w3.org/TR/html4/strict.dtd">\r\n'
    '<HTML><HEAD><TITLE>Bad Request</TITLE>\r\n'
    '<META HTTP-EQUIV="Content-Type" Content="text/html; charset=us-ascii">'
    '</ HEAD >\r\n'
    '<BODY><h2>Bad Request - Invalid Hostname</h2>\r\n'
    '<hr><p>HTTP Error 400. The request hostname is invalid.</p>\r\n'
    '</BODY></HTML>';

const _page = '<html><body><form>Sign in</form></body></html>';

const _timeout = Duration(milliseconds: 500);

Future<HttpError> _answered(
  int status, {
  String body = '{}',
  String contentType = 'application/json',
  HttpMethod method = HttpMethod.get,
}) async {
  final server = await TestServer.start(
    (_, response) =>
        reply(response, status: status, body: body, contentType: contentType),
  );
  final client = clientFor(settingsFor(server.url()));
  final error = expectError(await client.send(request(method)));
  expect(error.response?.statusCode, status);
  expect(error.response?.text, body);
  expect(error.response?.headers['content-type'], [contentType]);
  return error;
}

Future<Uri> _closedPort() async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = socket.port;
  await socket.close();
  return Uri.parse('http://127.0.0.1:$port');
}

final _unknownHost = Uri.parse('http://${'a' * 64}.invalid');

Matcher _connectionFailed(bool failed) => isA<Unreachable>().having(
  (failure) => failure.connectionFailed,
  'connectionFailed',
  failed,
);

void main() {
  Matcher serverError(int status) =>
      isA<ServerError>().having((f) => f.statusCode, 'statusCode', status);

  final byStatus = <int, Matcher>{
    401: isA<AuthFailed>(),
    403: isA<Forbidden>(),
    404: isA<NotFound>(),
    409: isA<Conflict>(),
    421: isA<HostRejected>(),
    418: serverError(418),
    429: serverError(429),
    500: serverError(500),
    502: serverError(502),
    503: serverError(503),
    504: serverError(504),
  };
  for (final MapEntry(key: status, value: matcher) in byStatus.entries) {
    test('status $status', () async {
      expect((await _answered(status)).failure, matcher);
    });
  }

  test('a conflict carries the message of the server', () async {
    final error = await _answered(
      409,
      body: '{"message":"Series is being moved"}',
      contentType: 'application/json',
    );

    expect(error.failure, isA<Conflict>());
    expect((error.failure as Conflict).messages, ['Series is being moved']);
  });

  test('a conflict carries a bare JSON string of the server', () async {
    final error = await _answered(
      409,
      body:
          '"Unable to save subtitles file. Permission or path mapping '
          'issue?"',
    );

    expect((error.failure as Conflict).messages, [
      'Unable to save subtitles file. Permission or path mapping issue?',
    ]);
  });

  test('a conflict string has no markup or secret', () async {
    final error = await _answered(
      409,
      body: jsonEncode('<b>Taken</b> by $apiKey'),
    );

    final messages = (error.failure as Conflict).messages;
    expect(messages.single, contains('Taken'));
    expect(messages.single, isNot(contains('<')));
    expect(messages.single, isNot(contains(apiKey)));
  });

  test('a validation string is carried the same way', () async {
    final error = await _answered(400, body: '"Bad language"');

    expect((error.failure as Validation).messages, ['Bad language']);
  });

  for (final status in [400, 409]) {
    test(
      'status $status shows a long message cut and markup removed',
      () async {
        final long = await _answered(
          status,
          body: jsonEncode({'message': 'x' * 500}),
        );
        final markup = await _answered(
          status,
          body: jsonEncode({
            'message': '<b>Path</b> <script>bad()</script> is taken',
          }),
        );

        List<String> said(HttpError error) => switch (error.failure) {
          Validation(:final messages) || Conflict(:final messages) => messages,
          _ => const [],
        };
        expect(said(long).single.length, 203);
        expect(said(long).single, endsWith('...'));
        expect(said(markup).single, isNot(contains('<')));
        expect(said(markup).single, contains('Path'));
      },
    );
  }

  test('a conflict without a message carries none', () async {
    expect(((await _answered(409)).failure as Conflict).messages, isEmpty);
  });

  group('what the server says of its failure', () {
    Future<String?> said(
      String body, {
      String contentType = 'application/json',
      int status = 500,
    }) async {
      final error = await _answered(
        status,
        body: body,
        contentType: contentType,
      );
      final failure = error.failure;
      expect(failure, isA<ServerError>());
      return (failure as ServerError).message;
    }

    test('is the JSON string Bazarr answers with', () async {
      expect(
        await said('"All providers are throttled"'),
        'All providers are throttled',
      );
    });

    test('is a message, an error or a detail of an object', () async {
      expect(await said('{"message":"Boom"}'), 'Boom');
      expect(await said('{"error":"Bang"}'), 'Bang');
      expect(await said('{"detail":"Crash"}'), 'Crash');
    });

    test('is a plain text body', () async {
      expect(
        await said('  Upstream down\n', contentType: 'text/plain'),
        'Upstream down',
      );
    });

    test('is none for a web page, an empty body or other JSON', () async {
      expect(await said(_page, contentType: 'text/html'), isNull);
      expect(await said(_page), isNull);
      expect(await said('', contentType: 'text/plain'), isNull);
      expect(await said('{"message":42}'), isNull);
      expect(await said('[1,2]'), isNull);
    });

    test('has no markup, control characters, URLs or secrets', () async {
      final message = await said(
        r'"<b>Bad</b>\u0000 \u001b[31mred\u0007\r\nline '
        r'http://user:pw@host/x?token=1 <script>alert(1)"',
      );
      expect(message, isNot(contains('<')));
      expect(message, isNot(contains('script')));
      expect(message, isNot(contains('pw@')));
      expect(message, isNot(contains('http')));
      expect(message, isNot(matches(RegExp(r'[\u0000-\u001f]'))));
      expect(message, contains('Bad'));
      expect(message, contains('line'));
    });

    test('has no bidi or invisible characters', () async {
      for (final (name, escape) in const [
        ('a bidi override', r'\u202e'),
        ('a bidi isolate', r'\u2066'),
        ('a bidi mark', r'\u200f'),
        ('an Arabic letter mark', r'\u061c'),
        ('a zero width space', r'\u200b'),
        ('a word joiner', r'\u2060'),
        ('a soft hyphen', r'\u00ad'),
        ('a byte order mark', r'\ufeff'),
        ('a tag', r'\udb40\udc41'),
        ('a variation selector', r'\ufe0f'),
        ('a private use character', r'\ue000'),
        ('a line separator', r'\u2028'),
      ]) {
        final message = await said('"a${escape}b"');
        expect(message, anyOf('ab', 'a b'), reason: name);
      }
    });

    test('still hides a secret split by an invisible character', () async {
      final split = '${apiKey.substring(0, 3)}\\u200b${apiKey.substring(3)}';
      final message = await said('"key $split end"');
      expect(message, isNot(contains(apiKey)));
      expect(message, isNot(contains(apiKey.substring(3))));
    });

    test('is not cut inside a surrogate pair', () async {
      final message = await said('"${'\u{1F600}' * 500}"');
      expect(message, '${'\u{1F600}' * 200}...');
    });

    for (final k in [8, 20, 31]) {
      test('hides a key that straddles the input of $k characters', () async {
        const key = '0123456789abcdef0123456789abcdef';
        final message = await said('"${' ' * (2000 - k)}$key tail"');
        expect(message, isNot(contains(key.substring(0, 6))));
      });
    }

    test('hides a bearer token cut at 2000 characters', () async {
      final message = await said(
        '"${' ' * (2000 - 10)}Bearer Abc123xyz789QRStuv"',
      );
      expect(message, isNot(contains('Abc')));
    });

    test('hides a known credential cut at 2000 characters', () async {
      final message = await said('"${' ' * (2000 - 5)}$apiKey"');
      expect(message, isNot(contains('zq-a')));
    });

    test('keeps at most three marks on a character', () async {
      final message = await said('"a${'́' * 1500}b"');
      expect(message, 'a${'́' * 3}b');
    });

    test('is cut short', () async {
      final message = await said('"${'a' * 4000}"');
      expect(message!.length, lessThanOrEqualTo(203));
      expect(message, endsWith('...'));
    });

    for (final (name, unit) in const [
      ('spaces', ' '),
      ('control characters', '\u0001'),
      ('new lines', '\n'),
      ('line separators', ' '),
      ('marks', '́'),
    ]) {
      final run = unit * (name == 'marks' ? 5000000 : 6000000);
      test('is none for a huge body of $name', () async {
        expect(await said(run, contentType: 'text/plain'), isNull);
        expect(await said('"a${run}b"'), isNull);
      });
    }
  });

  test('a rejection names the credential the service uses', () async {
    for (final kind in [AuthKind.apiKey, AuthKind.userPassword]) {
      final server = await TestServer.start(
        (_, response) => reply(response, status: 401),
      );
      final client = clientFor(settingsFor(server.url(), authKind: kind));
      final failure = expectError(await client.send(request(HttpMethod.get)))
          .failure;
      expect(
        failure,
        isA<AuthFailed>().having((f) => f.authKind, 'kind', kind),
      );
    }
  });

  for (final status in [401, 403, 404, 502]) {
    test('status $status with a web page', () async {
      final error = await _answered(
        status,
        body: _page,
        contentType: 'text/html',
      );
      expect(error.failure, byStatus[status]);
    });
  }

  for (final method in [HttpMethod.get, HttpMethod.post]) {
    test('${method.name} answered with a web page was intercepted', () async {
      final error = await _answered(
        200,
        body: _page,
        contentType: 'text/html; charset=utf-8',
        method: method,
      );
      expect(error.failure, isA<ProxyInterception>());
    });
  }

  for (final contentType in ['text/plain', 'image/jpeg']) {
    test('$contentType is not a web page', () async {
      final server = await TestServer.start(
        (_, response) => reply(response, body: 'Ok.', contentType: contentType),
      );
      final client = clientFor(settingsFor(server.url()));

      expectOk(await client.send(get()));
    });
  }

  test('a rejected host name', () async {
    final error = await _answered(
      400,
      body: _invalidHostname,
      contentType: 'text/html',
    );
    expect(error.failure, isA<HostRejected>());
  });

  for (final (status, body, messages) in <(int, Object, List<String>)>[
    (
      400,
      [
        {'propertyName': 'path', 'errorMessage': 'Path is taken'},
        {'propertyName': 'tags', 'errorMessage': 'Unknown tag'},
      ],
      ['Path is taken', 'Unknown tag'],
    ),
    (422, {'message': 'Season is required'}, ['Season is required']),
    (
      400,
      {
        'title': 'One or more validation errors occurred.',
        'status': 400,
        'errors': {
          r'$.quality': ['The value could not be converted', 3],
          'releases': ['A release is required', ' '],
          'forced': 'not a list',
        },
        'traceId': '00-abc',
      },
      ['The value could not be converted', 'A release is required'],
    ),
    (
      400,
      {
        'errors': {'forced': 'not a list'},
        'message': 'Input payload validation failed',
      },
      ['Input payload validation failed'],
    ),
    (
      400,
      {
        'errors': {
          'url': ['<b>See</b> https://example.invalid/x'],
        },
      },
      ['See [redacted]'],
    ),
  ]) {
    test('status $status carries the server messages $messages', () async {
      final error = await _answered(status, body: jsonEncode(body));
      expect(
        error.failure,
        isA<Validation>().having((f) => f.messages, 'messages', messages),
      );
    });
  }

  for (final method in [HttpMethod.get, HttpMethod.post]) {
    group('${method.name} that never connected', () {
      test('to a closed port is unreachable', () async {
        final client = clientFor(settingsFor(await _closedPort()));

        final error = expectError(await client.send(request(method)));

        expect(error.failure, isA<Unreachable>());
        expect(error.response, isNull);
      });

      test('to an unknown host is a name failure', () async {
        final client = clientFor(settingsFor(_unknownHost));

        final error = expectError(await client.send(request(method)));

        expect(error.failure, isA<DnsFailure>());
        expect(error.response, isNull);
      });
    });
  }

  for (final method in [HttpMethod.get, HttpMethod.post]) {
    test('${method.name} to a server that speaks no TLS', () async {
      final server = await TestServer.start();
      final client = clientFor(
        settingsFor(server.url().replace(scheme: 'https')),
      );

      final result = await client.send(request(method));

      expect(expectError(result).failure, _connectionFailed(true));
      expect(server.requests, isEmpty);
    });

    test('${method.name} whose TLS handshake stalls', () async {
      final server = await RawServer.start();
      final client = clientFor(
        settingsFor(server.url().replace(scheme: 'https')),
        timeout: _timeout,
      );

      final result = await client.send(request(method));

      expect(expectError(result).failure, _connectionFailed(true));
    });

    test('${method.name} over https to an unknown host', () async {
      final client = clientFor(
        settingsFor(_unknownHost.replace(scheme: 'https')),
      );

      expectFailure<DnsFailure>(await client.send(request(method)));
    });
  }

  for (final (name, lose) in <(String, void Function(Socket))>[
    ('closed without an answer', (socket) => socket.destroy()),
    ('left without an answer', (_) {}),
  ]) {
    test('a read $name is unreachable', () async {
      final server = await RawServer.start((socket, _) => lose(socket));
      final client = clientFor(settingsFor(server.url()), timeout: _timeout);

      final error = expectError(await client.send(get()));

      expect(error.failure, _connectionFailed(false));
      expect(error.response, isNull);
    });
  }

  for (final (name, answer) in [
    ('that is not HTTP', 'SSH-2.0-OpenSSH_9.9\r\n\r\n'),
    (
      'with two lengths',
      'HTTP/1.1 200 OK\r\ncontent-length: 1\r\ncontent-length: 2\r\n\r\n{}',
    ),
    (
      'whose chunks are broken',
      'HTTP/1.1 200 OK\r\ntransfer-encoding: chunked\r\n\r\nzz\r\n',
    ),
    (
      'whose compression is broken',
      'HTTP/1.1 200 OK\r\ncontent-encoding: gzip\r\n'
          'content-length: 9\r\nconnection: close\r\n\r\nnot gzip!',
    ),
  ]) {
    test('an answer $name is malformed', () async {
      final server = await RawServer.start((socket, _) {
        socket.write(answer);
        socket.flush().whenComplete(socket.destroy);
      });
      final client = clientFor(settingsFor(server.url()));

      expect(
        expectFailure<MalformedResponse>(await client.send(get())).tooLarge,
        isFalse,
      );
    });
  }

  for (final method in [HttpMethod.get, HttpMethod.post]) {
    test('${method.name} timing out without permission', () async {
      final server = await RawServer.start();
      final permission = FakePermission(LocalNetworkPermissionState.denied);
      final client = clientFor(
        settingsFor(server.url()),
        permission: permission,
        timeout: _timeout,
      );

      expectFailure<PermissionDenied>(await client.send(request(method)));

      expect(permission.hosts, contains('127.0.0.1'));
    });
  }

  test('a timeout with permission is unreachable', () async {
    final server = await RawServer.start();
    final client = clientFor(
      settingsFor(server.url()),
      permission: FakePermission(LocalNetworkPermissionState.granted),
      timeout: _timeout,
    );

    expectFailure<Unreachable>(await client.send(get()));
  });

  test(
    'a timeout on a network the permission does not cover says so',
    () async {
      final server = await RawServer.start();
      final client = clientFor(
        settingsFor(server.url()),
        permission: FakePermission(LocalNetworkPermissionState.notCovered),
        timeout: _timeout,
      );

      final failure = expectFailure<Unreachable>(await client.send(get()));

      expect(failure.networkNotCovered, isTrue);
    },
  );

  for (final state in [
    LocalNetworkPermissionState.notRequired,
    LocalNetworkPermissionState.granted,
  ]) {
    test(
      'a timeout with the permission ${state.name} does not say so',
      () async {
        final server = await RawServer.start();
        final client = clientFor(
          settingsFor(server.url()),
          permission: FakePermission(state),
          timeout: _timeout,
        );

        final failure = expectFailure<Unreachable>(await client.send(get()));

        expect(failure.networkNotCovered, isFalse);
      },
    );
  }

  test('a refused connection never says the network is not covered', () async {
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final url = Uri.parse('http://127.0.0.1:${socket.port}');
    await socket.close();
    final client = clientFor(
      settingsFor(url),
      permission: FakePermission(LocalNetworkPermissionState.notCovered),
      timeout: _timeout,
    );

    final failure = expectFailure<Unreachable>(await client.send(get()));

    expect(failure.networkNotCovered, isFalse);
  });

  for (final (method, matcher) in [
    (HttpMethod.get, isA<Unreachable>()),
    (HttpMethod.post, isA<OutcomeUnknown>()),
  ]) {
    test('${method.name} answered too slowly is given up', () async {
      final closed = Completer<void>();
      final server = await RawServer.start((socket, _) {
        socket.write('HTTP/1.1 200 OK\r\ncontent-length: 1000\r\n\r\n');
        final trickle = Timer.periodic(
          const Duration(milliseconds: 50),
          (_) => socket.write('x'),
        );
        socket.done.whenComplete(() {
          trickle.cancel();
          closed.complete();
        }).ignore();
        addTearDown(trickle.cancel);
      });
      final client = clientFor(
        settingsFor(server.url()),
        permission: FakePermission(LocalNetworkPermissionState.denied),
        timeout: const Duration(milliseconds: 200),
      );

      final error = expectError(await client.send(request(method)));

      expect(error.failure, matcher);
      await closed.future.timeout(const Duration(seconds: 5));
      expect(server.requests, hasLength(1));
    });
  }

  group('nothing is sent', () {
    test('without settings', () async {
      final client = loadingClient(() async => null);

      expectError(await client.send(get()));
    });

    test('when the settings cannot be read', () async {
      final client = loadingClient(
        () async => throw const FileSystemException('keystore'),
      );

      expectError(await client.send(get()));
    });

    for (final (name, bad) in const [
      ('API key', Credential(apiKey: '$apiKey\nX-Other: 1')),
      ('custom header', Credential(customHeaders: {'X-Id': '$customValue\r'})),
    ]) {
      test('when the $name cannot be a header', () async {
        final server = await RawServer.start();
        final client = clientFor(settingsFor(server.url(), credential: bad));

        expectError(await client.send(get()));

        await pause();
        expect(server.bytes, isEmpty);
      });
    }
  });
}
