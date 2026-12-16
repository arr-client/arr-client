library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../network/certificates.dart';
import '../network/support.dart';
import 'support.dart';

final class _Recording implements ServiceHttpClient {
  final requests = <ServiceRequest>[];

  ServiceFailure? refuses;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    if (refuses case final failure?) return Err(HttpError(failure));
    return Ok(ServiceResponse(statusCode: 200, bytes: onePixel));
  }
}

void main() {
  setUpImages();

  ArtworkLoader loaderFor(ConnectionSettings settings) =>
      cacheIn(temporaryDirectory()).loaderFor('radarr-1', clientFor(settings));

  test('is asked for under the artwork size limit', () async {
    final client = _Recording();
    final loader = cacheIn(temporaryDirectory()).loaderFor('radarr-1', client);

    await widthOf(loader.image(instanceImage('/api/v3/mediacover/1/p.jpg')));

    expect(client.requests.single.maxBytes, ResponseLimit.artwork);
  });

  test('carries the local refusal of its image to the request', () async {
    final client = _Recording();
    final loader = cacheIn(temporaryDirectory()).loaderFor('bazarr-1', client);

    await widthOf(loader.image(instanceImage('images/a.jpg')));
    await widthOf(
      loader.image(
        const MediaImage(
          type: MediaImageType.poster,
          instancePath: 'images/b.jpg',
          refusalIsLocal: true,
        ),
      ),
    );

    expect(client.requests.map((r) => r.refusalIsLocal), [false, true]);
  });

  for (final failure in <ServiceFailure>[
    const AuthFailed(),
    const Forbidden(),
  ]) {
    test('says a ${failure.runtimeType} answer was a refusal', () async {
      final client = _Recording()..refuses = failure;
      final loader = cacheIn(temporaryDirectory())
          .loaderFor('bazarr-1', client);
      final stream = loader
          .image(instanceImage('images/a.jpg'))!
          .resolve(ImageConfiguration.empty);
      final error = Completer<Object>();
      stream.addListener(
        ImageStreamListener(
          (_, _) {},
          onError: (Object caught, StackTrace? _) => error.complete(caught),
        ),
      );

      final caught = await error.future;

      expect(
        caught,
        isA<ArtworkException>().having((e) => e.refused, 'refused', isTrue),
      );
    });
  }

  test('does not call another failure a refusal', () async {
    final client = _Recording()..refuses = const NotFound();
    final loader = cacheIn(temporaryDirectory()).loaderFor('bazarr-1', client);
    final stream = loader
        .image(instanceImage('images/a.jpg'))!
        .resolve(ImageConfiguration.empty);
    final error = Completer<Object>();
    stream.addListener(
      ImageStreamListener(
        (_, _) {},
        onError: (Object caught, StackTrace? _) => error.complete(caught),
      ),
    );

    final caught = await error.future;

    expect(
      caught,
      isA<ArtworkException>().having((e) => e.refused, 'refused', isFalse),
    );
  });

  test('is read under the address with the credential and query', () async {
    final server = await pictureServer(twoPixels);
    final loader = loaderFor(settingsFor(server.url('/radarr')));

    final width = await widthOf(
      loader.image(
        instanceImage('/api/v3/mediacover/1/a%20poster.jpg?lastWrite=63%2B1&x'),
      ),
    );

    expect(width, 2);
    final received = server.requests.single;
    expect(
      received.target,
      '/radarr/api/v3/mediacover/1/a%20poster.jpg?lastWrite=63%2B1&x=',
    );
    expect(received.headers['x-api-key'], apiKey);
    expect(received.headers['authorization'], basicHeader);
    expect(received.headers['x-proxy-id'], customValue);
    expect(received.headers['cookie'], sessionCookie);
  });

  test('follows a redirect within the origin', () async {
    final server = await TestServer.start(
      (received, response) => received.target == '/poster'
          ? reply(response, status: 302, headers: {'location': '/moved'})
          : picture(response, onePixel),
    );
    final loader = loaderFor(settingsFor(server.url()));

    expect(await widthOf(loader.image(instanceImage('poster'))), 1);
    expect(server.requests.map((r) => r.target), ['/poster', '/moved']);
  });

  test('does not follow a redirect to another origin', () async {
    final other = await RawServer.start();
    final server = await TestServer.start(
      (_, response) => reply(
        response,
        status: 302,
        headers: {'location': '${other.url('/steal')}'},
      ),
    );
    final loader = loaderFor(settingsFor(server.url()));

    await expectLater(
      widthOf(loader.image(instanceImage('poster'))),
      throwsArtworkException,
    );
    await pause();
    expect(other.connections, 0);
  });

  test('sends nothing to a certificate that does not match the pin', () async {
    final server = await TlsServer.start(
      TestCertificate.selfSigned.serverContext(),
    );
    final loader = loaderFor(
      settingsFor(
        server.url(),
        certPin: TestCertificate.selfSignedOther.sha256,
      ),
    );

    await expectLater(
      widthOf(loader.image(instanceImage('poster'))),
      throwsA(
        isA<ArtworkException>().having(
          (e) => e.reason,
          'reason',
          'CertificateChanged',
        ),
      ),
    );
    await server.closedByClient();
    expect(server.bytes, isEmpty);
  });

  test('is read from a server whose certificate became a valid one', () async {
    final server = await TlsServer.start(TestCertificate.leaf.serverContext());
    final loader = loaderFor(
      settingsFor(
        server.url(),
        certPin: TestCertificate.selfSigned.sha256,
        customCa: TestCertificate.ca.pem,
      ),
    );

    await expectLater(
      widthOf(loader.image(instanceImage('poster'))),
      throwsA(anything),
    );

    expect(server.received, startsWith('GET /poster HTTP/1.1'));
  });

  for (final certificate in [
    TestCertificate.selfSigned,
    TestCertificate.leaf,
    TestCertificate.leafExpired,
    TestCertificate.leafFuture,
    TestCertificate.leafWrongHost,
    TestCertificate.leafExpiredIntermediate,
  ]) {
    test('is read once ${certificate.file} is accepted', () async {
      final server = await TlsServer.start(certificate.serverContext());
      final loader = loaderFor(
        settingsFor(server.url(), certPin: certificate.sha256),
      );

      await expectLater(
        widthOf(loader.image(instanceImage('poster'))),
        throwsA(anything),
      );

      expect(server.received, startsWith('GET /poster HTTP/1.1'));
    });
  }

  test('is read from a server with the pinned certificate', () async {
    final server = await TlsServer.start(
      TestCertificate.selfSigned.serverContext(),
    );
    final loader = loaderFor(
      settingsFor(server.url(), certPin: TestCertificate.selfSigned.sha256),
    );

    await expectLater(
      widthOf(loader.image(instanceImage('poster'))),
      throwsA(anything),
    );

    expect(server.received, startsWith('GET /poster HTTP/1.1'));
    expect(server.received, contains(apiKey));
  });

  test('a path that looks like a host stays on the instance', () async {
    final server = await pictureServer(onePixel);
    final loader = loaderFor(settingsFor(server.url('/base')));

    expect(
      await widthOf(loader.image(instanceImage('//elsewhere.example/x'))),
      1,
    );

    expect(server.requests.single.target, '/base/elsewhere.example/x');
  });

  for (final path in [
    '',
    '/',
    '?h=1',
    'http://elsewhere/poster',
    '//elsewhere.example:80/poster',
    '../poster',
    '%2e%2e/poster',
    'a%2Fb',
    r'a\b',
    'broken%zz',
    'a%ff',
    'a%C3',
    'poster?h=%ff',
    'poster?%ff=1',
  ]) {
    test('"$path" is no path to load', () {
      final loader = loaderFor(settingsFor(Uri.parse('http://127.0.0.1:1')));

      expect(loader.image(instanceImage(path)), isNull);
    });
  }

  test('an unusable path leaves the remote address', () async {
    final remote = await pictureServer(threePixels);
    final loader = loaderFor(settingsFor(Uri.parse('http://127.0.0.1:1')));

    final width = await widthOf(
      loader.image(instanceImage('../x', remoteUrl: remote.url('/p'))),
    );

    expect(width, 3);
  });

  test('is preferred to the remote address, even when it fails', () async {
    final server = await TestServer.start(
      (_, response) => reply(response, status: 500),
    );
    final remote = await RawServer.start();
    final loader = loaderFor(settingsFor(server.url()));

    await expectLater(
      widthOf(
        loader.image(instanceImage('poster', remoteUrl: remote.url('/p'))),
      ),
      throwsArtworkException,
    );
    await pause();
    expect(remote.connections, 0);
  });
}
