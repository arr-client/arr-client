/// Servers on the device's loopback interface, which the app under test reaches
/// as it would any other: over real sockets, over http or https.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'certificates.dart';

/// A request a [FakeServer] received.
typedef ReceivedRequest = ({
  String method,
  String path,
  Map<String, List<String>> query,
  Map<String, String> headers,
  String body,
});

/// What a [FakeServer] answers.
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

  /// A body that is already bytes: a picture, or JSON that is encoded once
  /// because it is large.
  const Reply.bytes(List<int> bytes, {String contentType = 'application/json'})
    : this(200, bytes: bytes, contentType: contentType);

  final int status;
  final String body;
  final String contentType;
  final Map<String, String> headers;

  /// Sent in place of [body].
  final List<int>? bytes;
}

/// How a server answers. Called for every request.
typedef Handler = Reply Function(ReceivedRequest request);

/// One server on 127.0.0.1, on a port the system chooses.
final class FakeServer {
  FakeServer._(this._server, this._secure, this.handler) : port = _server.port;

  /// With a [certificate] the server speaks https.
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

  /// Replaced to change how the server answers from now on.
  Handler handler;

  Future<void>? _held;

  /// Receives requests from now on, and answers none of them until the result
  /// is completed.
  Completer<void> hold() {
    final release = Completer<void>();
    _held = release.future;
    return release;
  }

  /// Every request received, oldest first.
  final requests = <ReceivedRequest>[];

  /// Kept, so that [reopen] knows it once the server is closed.
  final int port;

  /// The address as the user types it.
  String get address => '${_secure ? 'https' : 'http'}://127.0.0.1:$port';

  /// Comes back on the same port with [certificate], dropping every connection.
  Future<void> present(TestCertificate certificate) async {
    await _server.close(force: true);
    _server = await _bind(port, certificate);
    _listen();
  }

  Future<void> close() => _server.close(force: true);

  /// Listens again on the same port after [close].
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
    // A handshake that the app gives up, as it does with a certificate that it
    // does not accept.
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
    } on IOException {
      // The app closed the connection.
    }
  }
}
