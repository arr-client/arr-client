library;

import 'dart:async';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _limit = 1000;

ServiceRequest _read({int maxBytes = _limit, String path = 'api'}) =>
    ServiceRequest(HttpMethod.get, path, maxBytes: maxBytes);

Future<TestServer> _serving(
  int total, {
  bool chunked = false,
  int status = 200,
}) => TestServer.start((_, response) async {
  response.statusCode = status;
  response.headers.set('content-type', 'application/json');
  if (chunked) {
    response.headers.chunkedTransferEncoding = true;
  } else {
    response.contentLength = total;
  }
  var sent = 0;
  try {
    while (sent < total) {
      final size = total - sent < 100 ? total - sent : 100;
      response.add(List.filled(size, 0x20));
      sent += size;
      await response.flush();
    }
    await response.close();
  } on Object {
    return;
  }
});

void main() {
  test('the limits are generous for lists and finite for everything', () {
    expect(ResponseLimit.api, greaterThanOrEqualTo(32 * 1024 * 1024));
    expect(ResponseLimit.artwork, greaterThanOrEqualTo(10 * 1024 * 1024));
    expect(ResponseLimit.file, greaterThan(ResponseLimit.api));
    expect(ResponseLimit.file, lessThan(2 * 1024 * 1024 * 1024));
    expect(ServiceRequest(HttpMethod.get, 'api').maxBytes, ResponseLimit.api);
  });

  test('an answer of exactly the limit is read', () async {
    final server = await _serving(_limit);
    final client = clientFor(settingsFor(server.url()));

    final response = expectOk(await client.send(_read()));

    expect(response.bytes, hasLength(_limit));
  });

  test('a chunked answer of exactly the limit is read', () async {
    final server = await _serving(_limit, chunked: true);
    final client = clientFor(settingsFor(server.url()));

    final response = expectOk(await client.send(_read()));

    expect(response.bytes, hasLength(_limit));
  });

  test('an answer one byte over the limit is malformed', () async {
    final server = await _serving(_limit + 1);
    final client = clientFor(settingsFor(server.url()));

    expect(
      expectFailure<MalformedResponse>(await client.send(_read())).tooLarge,
      isTrue,
    );
  });

  test('a chunked answer without a length is cut off over the limit', () async {
    final server = await _serving(_limit + 1, chunked: true);
    final client = clientFor(settingsFor(server.url()));

    expect(
      expectFailure<MalformedResponse>(await client.send(_read())).tooLarge,
      isTrue,
    );
  });

  test('an answer that claims too much is refused before it is read', () async {
    final server = await RawServer.start((socket, _) {
      socket.write('HTTP/1.1 200 OK\r\ncontent-length: 900000000000\r\n\r\n{');
    });
    final client = clientFor(settingsFor(server.url()));

    expect(
      expectFailure<MalformedResponse>(await client.send(_read())).tooLarge,
      isTrue,
    );
  });

  test('an endless answer stops the download', () async {
    final stopped = Completer<void>();
    final server = await TestServer.start((_, response) async {
      response.headers.chunkedTransferEncoding = true;
      unawaited(
        response.done.then(
          (_) => stopped.complete(),
          onError: (Object _) => stopped.complete(),
        ),
      );
      while (!stopped.isCompleted) {
        response.add(List.filled(100, 0x20));
        await Future<void>.delayed(Duration.zero);
      }
    });
    final client = clientFor(settingsFor(server.url()));

    expectFailure<MalformedResponse>(await client.send(_read()));

    await stopped.future.timeout(const Duration(seconds: 5));
  });

  test('an error answer over the limit is malformed too', () async {
    final server = await _serving(_limit + 1, status: 500);
    final client = clientFor(settingsFor(server.url()));

    expectFailure<MalformedResponse>(await client.send(_read()));
  });

  test('a write whose answer is too large has an unknown outcome', () async {
    final server = await _serving(_limit + 1);
    final client = clientFor(settingsFor(server.url()));

    final failure = expectError(
      await client.send(
        ServiceRequest(
          HttpMethod.post,
          'api',
          body: const JsonBody({'id': 1}),
          maxBytes: _limit,
        ),
      ),
    );

    expect(failure.failure, isA<OutcomeUnknown>());
  });

  test('a too large answer is not retried', () async {
    final server = await _serving(_limit + 1);
    final client = clientFor(settingsFor(server.url()));

    await client.send(_read());

    expect(server.requests, hasLength(1));
  });

  test('the next request on the client still works', () async {
    final server = await _serving(_limit + 1);
    final client = clientFor(settingsFor(server.url()));
    await client.send(_read());

    final response = expectOk(await client.send(_read(maxBytes: _limit + 1)));

    expect(response.bytes, hasLength(_limit + 1));
  });

  test('a compressed answer is measured after it is unpacked', () async {
    final server = await TestServer.start((_, response) async {
      response.headers.set('content-encoding', 'gzip');
      response.add(gzip.encode(List.filled(_limit + 1, 0x20)));
      await response.close();
    });
    final client = clientFor(settingsFor(server.url()));

    expectFailure<MalformedResponse>(await client.send(_read()));
  });

  test('the default limit leaves an ordinary answer alone', () async {
    final server = await _serving(200000);
    final client = clientFor(settingsFor(server.url()));

    final response = expectOk(
      await client.send(ServiceRequest(HttpMethod.get, 'api')),
    );

    expect(response.bytes, hasLength(200000));
  });
}
