library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

MultipartBody _body({
  Map<String, String> fields = const {'language': 'nl', 'forced': 'false'},
  String filename = 'film.nl.srt',
  String text = '1\n00:00:01,000 --> 00:00:02,000\nGoedendag é\n',
}) => MultipartBody(
  fields: fields,
  file: MultipartFile(
    field: 'file',
    filename: filename,
    bytes: Uint8List.fromList(utf8.encode(text)),
  ),
);

String _boundaryOf(String contentType) {
  final match = RegExp(r'^multipart/form-data; boundary=(\S+)$')
      .firstMatch(contentType);
  expect(match, isNotNull, reason: contentType);
  return match![1]!;
}

List<String> _parts(String body, String boundary) {
  expect(body, endsWith('--$boundary--\r\n'));
  return body
      .substring(0, body.length - '--$boundary--\r\n'.length)
      .split('--$boundary\r\n')
      .where((part) => part.isNotEmpty)
      .toList();
}

void main() {
  test('sends the fields and the file as a multipart form', () async {
    final server = await TestServer.start();
    final client = clientFor(settingsFor(server.url()));
    final body = _body();

    expectOk(
      await client.send(
        ServiceRequest(HttpMethod.post, 'api/upload', body: body),
      ),
    );

    final received = server.requests.single;
    expect(received.method, 'POST');
    final boundary = _boundaryOf(received.headers['content-type']!);
    expect(boundary, body.boundary);
    final parts = _parts(received.body, boundary);
    expect(parts, hasLength(3));
    expect(
      parts[0],
      'Content-Disposition: form-data; name="language"\r\n\r\nnl\r\n',
    );
    expect(
      parts[1],
      'Content-Disposition: form-data; name="forced"\r\n\r\nfalse\r\n',
    );
    expect(
      parts[2],
      'Content-Disposition: form-data; name="file"; filename="film.nl.srt"\r\n'
      'Content-Type: application/octet-stream\r\n\r\n'
      '1\n00:00:01,000 --> 00:00:02,000\nGoedendag é\n\r\n',
    );
    expect(received.headers['x-api-key'], apiKey);
  });

  test('sends the bytes of the file as they are', () {
    final bytes = Uint8List.fromList(List.generate(256, (i) => i));
    final body = MultipartBody(
      fields: const {},
      file: MultipartFile(field: 'file', filename: 'a.srt', bytes: bytes),
    );

    final encoded = body.encode();
    final header = utf8.encode(
      '--${body.boundary}\r\n'
      'Content-Disposition: form-data; name="file"; filename="a.srt"\r\n'
      'Content-Type: application/octet-stream\r\n\r\n',
    );
    final footer = utf8.encode('\r\n--${body.boundary}--\r\n');
    expect(encoded.sublist(0, header.length), header);
    expect(encoded.sublist(header.length, header.length + 256), bytes);
    expect(encoded.sublist(header.length + 256), footer);
  });

  test('a file name cannot break out of its header', () {
    final body = _body(filename: 'a"; name="x\r\nX-Evil: 1\\.srt');

    final text = utf8.decode(body.encode());

    expect(text, isNot(contains('\r\nX-Evil')));
    expect(text, contains('filename="a_; name=_x__X-Evil: 1_.srt"'));
  });

  test('a field name cannot break out of its header', () {
    final body = _body(fields: {'a"\r\nX-Evil: 1': 'v'});

    expect(utf8.decode(body.encode()), isNot(contains('\r\nX-Evil')));
  });

  test('every request has its own boundary, absent from the file', () {
    final first = _body();
    final second = _body();
    expect(first.boundary, isNot(second.boundary));
    expect(first.boundary, startsWith('----arrclient'));
    expect(utf8.decode(first.file.bytes), isNot(contains(first.boundary)));
  });

  test('the file and its name are not in the text form', () {
    final body = _body(filename: 'private.srt', text: 'secret words');

    expect('$body', isNot(contains('private')));
    expect('$body', isNot(contains('secret')));
    expect('${body.file}', isNot(contains('private')));
    expect('${body.file}', isNot(contains('secret')));
  });

  test('is sent once and a refusal is returned as it is', () async {
    final server = await TestServer.start(
      (_, response) => reply(
        response,
        status: 409,
        body: '"Unable to save subtitles file."',
      ),
    );
    final client = clientFor(settingsFor(server.url()));

    final error = expectError(
      await client.send(
        ServiceRequest(HttpMethod.post, 'api/upload', body: _body()),
      ),
    );

    expect(server.requests, hasLength(1));
    expect((error.failure as Conflict).messages, [
      'Unable to save subtitles file.',
    ]);
  });

  test('chooses another boundary when the file holds the first one', () {
    final first = '----arrclient${'0' * 32}';
    final body = MultipartBody(
      fields: const {},
      file: MultipartFile(
        field: 'file',
        filename: 'a.srt',
        bytes: Uint8List.fromList(utf8.encode('x $first y')),
      ),
      random: _Sequence(),
    );

    expect(body.boundary, '----arrclient${'1' * 32}');
  });
}

class _Sequence implements Random {
  var _calls = 0;

  @override
  int nextInt(int max) => _calls++ < 32 ? 0 : 1;

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0;
}
