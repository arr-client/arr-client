/// A pin beside the system's own validation (FR-005, research R4).
///
/// A test cannot have a certificate that a public authority signed, so the test
/// authority is added to the default context, which is the one the client uses
/// for the system's roots. That holds for the whole isolate, which is why these
/// tests have a file of their own.
library;

import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'certificates.dart';
import 'support.dart';

/// An accepted certificate that none of these servers presents.
final _pin = TestCertificate.selfSigned.sha256;

Future<TlsServer> _serving(TestCertificate certificate) =>
    TlsServer.start(certificate.serverContext());

Future<void> _accepted(TlsServer server, {Uri? url, String? certPin}) async {
  final client = clientFor(
    settingsFor(url ?? server.url(), certPin: certPin ?? _pin),
  );

  expect(expectOk(await client.send(get())).text, '{}');

  expect(server.received, startsWith('GET /api '));
  expect(server.received.toLowerCase(), contains('x-api-key: $apiKey'));
}

Future<void> _refused(
  TlsServer server,
  TestCertificate certificate, {
  Uri? url,
  HttpMethod method = HttpMethod.post,
}) async {
  final client = clientFor(settingsFor(url ?? server.url(), certPin: _pin));

  final failure = expectFailure<CertificateChanged>(
    await client.send(request(method)),
  );

  expect(failure.certificate.sha256, certificate.sha256);
  await server.closedByClient();
  expect(server.connections, greaterThan(0));
  expect(server.bytes, isEmpty);
}

/// [server] by name, which only some certificates are for.
Uri _byName(TlsServer server) => Uri.parse('https://localhost:${server.port}');

void main() {
  setUpAll(() {
    SecurityContext.defaultContext.setTrustedCertificatesBytes(
      utf8.encode(TestCertificate.ca.pem),
    );
  });

  for (final certificate in [
    TestCertificate.leaf,
    TestCertificate.leafRenewed,
  ]) {
    test('accepts ${certificate.file}, valid but not the pinned one', () async {
      await _accepted(await _serving(certificate));
    });
  }

  test('accepts a valid certificate of a host name', () async {
    final server = await _serving(TestCertificate.leaf);

    await _accepted(server, url: _byName(server));
  });

  for (final certificate in [
    TestCertificate.leafWrongHost,
    TestCertificate.leafExpired,
    TestCertificate.selfSignedOther,
    TestCertificate.selfSignedStale,
  ]) {
    test('refuses ${certificate.file}, which does not validate', () async {
      await _refused(await _serving(certificate), certificate);
    });
  }

  test('refuses a certificate for other names than the one used', () async {
    final server = await _serving(TestCertificate.leafWrongHost);

    await _refused(server, TestCertificate.leafWrongHost, url: _byName(server));
  });

  test('still accepts the pinned certificate', () async {
    final server = await _serving(TestCertificate.selfSignedStale);

    await _accepted(server, certPin: TestCertificate.selfSignedStale.sha256);
  });

  test('checks every connection of a redirect within the origin', () async {
    final server = await TlsServer.start(
      TestCertificate.leaf.serverContext(),
      response:
          'HTTP/1.1 302 Found\r\n'
          'location: /next\r\n'
          'connection: close\r\n'
          'content-length: 0\r\n'
          '\r\n',
    );
    final client = clientFor(settingsFor(server.url(), certPin: _pin));

    expectFailure<Redirected>(await client.send(get()));

    expect(server.received, contains('GET /next '));
  });

  test('does not follow a redirect to another origin', () async {
    final target = await _serving(TestCertificate.leaf);
    final server = await TlsServer.start(
      TestCertificate.leaf.serverContext(),
      response:
          'HTTP/1.1 302 Found\r\n'
          'location: ${target.url('/steal')}\r\n'
          'content-length: 0\r\n'
          '\r\n',
    );
    final client = clientFor(settingsFor(server.url(), certPin: _pin));

    expectFailure<Redirected>(await client.send(get()));

    await pause();
    expect(target.connections, 0);
  });
}
