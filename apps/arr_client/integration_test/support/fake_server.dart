library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'certificates.dart';

typedef ReceivedRequest = ({
  String method,
  String path,
  Map<String, List<String>> query,
  Map<String, String> headers,
  String body,
});

final class Reply {
  const Reply(
    this.status, {
    this.body = '',
    this.contentType = 'text/plain',
    this.headers = const {},
    this.bytes,
  });

  Reply.json(Object? value, {int status = 200})
    : this(status, body: jsonEncode(value), contentType: 'application/json');

  const Reply.webPage(String body, {int status = 200})
    : this(status, body: body, contentType: 'text/html');

  Reply.redirect(String location) : this(302, headers: {'location': location});

  const Reply.bytes(List<int> bytes, {String contentType = 'application/json'})
    : this(200, bytes: bytes, contentType: contentType);

  final int status;
  final String body;
  final String contentType;
  final Map<String, String> headers;

  final List<int>? bytes;
}

typedef Handler = Reply Function(ReceivedRequest request);

final class FakeServer {
  FakeServer._(this._server, this._secure, this.handler) : port = _server.port;

  static Future<FakeServer> start(
    Handler handler, {
    TestCertificate? certificate,
  }) async {
    final fake = FakeServer._(
      await _bind(0, certificate),
      certificate != null,
      handler,
    );
    fake._listen();
    return fake;
  }

  HttpServer _server;
  final bool _secure;

  Handler handler;

  Future<void>? _held;

  Completer<void> hold() {
    final release = Completer<void>();
    _held = release.future;
    return release;
  }

  final requests = <ReceivedRequest>[];

  final int port;

  String get address => '${_secure ? 'https' : 'http'}://127.0.0.1:$port';

  Future<void> present(TestCertificate certificate) async {
    await _server.close(force: true);
    _server = await _bind(port, certificate);
    _listen();
  }

  Future<void> close() => _server.close(force: true);

  Future<void> reopen() async {
    _server = await _bind(port, null);
    _listen();
  }

  static Future<HttpServer> _bind(int port, TestCertificate? certificate) {
    if (certificate == null) {
      return HttpServer.bind(InternetAddress.loopbackIPv4, port);
    }
    final context = SecurityContext()
      ..useCertificateChainBytes(utf8.encode(certificate.chain))
      ..usePrivateKeyBytes(utf8.encode(certificate.key));
    return HttpServer.bindSecure(InternetAddress.loopbackIPv4, port, context);
  }

  void _listen() => _server.listen(
    (request) => unawaited(_answer(request)),
    onError: (Object _) {},
  );

  Future<void> _answer(HttpRequest request) async {
    try {
      final body = await utf8.decodeStream(request);
      final headers = <String, String>{};
      request.headers.forEach((name, values) => headers[name] = values.join());
      final received = (
        method: request.method,
        path: request.uri.path,
        query: request.uri.queryParametersAll,
        headers: headers,
        body: body,
      );
      requests.add(received);
      final reply = handler(received);
      await _held;
      request.response
        ..statusCode = reply.status
        ..headers.set('content-type', reply.contentType);
      reply.headers.forEach(request.response.headers.set);
      if (reply.bytes case final bytes?) {
        request.response.add(bytes);
      } else {
        request.response.write(reply.body);
      }
      await request.response.close();
    } on IOException catch (_) {}
  }
}
