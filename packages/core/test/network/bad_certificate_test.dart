/// Every kind of bad certificate is refused with nothing sent, shows its leaf,
/// and once that is accepted is used by everything (FR-005, research R4).
library;

import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'certificates.dart';
import 'support.dart';

/// One fault: what the server presents, the chain it sends after it, the
/// authority that the instance has imported, and the name it is reached by.
typedef _Case = ({
  String name,
  TestCertificate leaf,
  List<TestCertificate> chain,
  TestCertificate? authority,
  String host,
});

_Case _case(
  String name,
  TestCertificate leaf, {
  List<TestCertificate> chain = const [],
  TestCertificate? authority,
  String host = '127.0.0.1',
}) => (name: name, leaf: leaf, chain: chain, authority: authority, host: host);

// Where an authority is given it vouches for the root, so that the fault named
// is the only one.
final _cases = [
  _case('self-signed', TestCertificate.selfSigned),
  _case('of an unknown authority', TestCertificate.leaf),
  _case('expired', TestCertificate.leafExpired, authority: TestCertificate.ca),
  _case(
    'not valid yet',
    TestCertificate.leafFuture,
    chain: [TestCertificate.intermediate],
    authority: TestCertificate.chainCa,
  ),
  _case(
    'for another address',
    TestCertificate.leafWrongHost,
    authority: TestCertificate.ca,
  ),
  _case(
    'for another name',
    TestCertificate.leafWrongHost,
    authority: TestCertificate.ca,
    host: 'localhost',
  ),
  _case(
    'expired, for another host and self-signed',
    TestCertificate.selfSignedStale,
  ),
  _case(
    'sent without its intermediate',
    TestCertificate.leafChain,
    authority: TestCertificate.chainCa,
  ),
  _case(
    'under an expired intermediate',
    TestCertificate.leafExpiredIntermediate,
    chain: [TestCertificate.intermediateExpired],
    authority: TestCertificate.chainCa,
  ),
  _case(
    'under an intermediate that is no authority',
    TestCertificate.leafNotCaIntermediate,
    chain: [TestCertificate.intermediateNotCa],
    authority: TestCertificate.chainCa,
  ),
  _case(
    'whose signature does not verify',
    TestCertificate.leafChain,
    chain: [TestCertificate.intermediateImpostor],
    authority: TestCertificate.chainCa,
  ),
];

Future<TlsServer> _serving(_Case bad) =>
    TlsServer.start(bad.leaf.serverContext(chain: bad.chain));

ConnectionSettings _settings(TlsServer server, _Case bad, {String? certPin}) =>
    settingsFor(
      Uri.parse('https://${bad.host}:${server.port}'),
      certPin: certPin,
      customCa: bad.authority?.pem,
    );

void main() {
  // The control: the chain of these tests passes where nothing is wrong.
  test('a chain in order needs no acceptance', () async {
    final server = await TlsServer.start(
      TestCertificate.leafChain.serverContext(
        chain: [TestCertificate.intermediate],
      ),
    );
    final client = clientFor(
      settingsFor(server.url(), customCa: TestCertificate.chainCa.pem),
    );

    expectOk(await client.send(get()));
  });

  for (final bad in _cases) {
    group('a certificate ${bad.name}', () {
      test('is refused, and its leaf shown', () async {
        final server = await _serving(bad);
        final client = clientFor(_settings(server, bad));

        final failure = expectFailure<CertificateUntrusted>(
          await client.send(request(HttpMethod.post)),
        );

        expect(failure.certificate.sha256, bad.leaf.sha256);
        await server.closedByClient();
        expect(server.bytes, isEmpty);
      });

      test('once accepted, is read from and written to', () async {
        final server = await _serving(bad);
        final shown = expectFailure<CertificateUntrusted>(
          await clientFor(_settings(server, bad)).send(get()),
        ).certificate;
        final client = clientFor(_settings(server, bad, certPin: shown.sha256));

        for (final method in HttpMethod.values) {
          expectOk(await client.send(request(method)));
        }

        for (final method in HttpMethod.values) {
          expect(
            server.received,
            contains('${method.name.toUpperCase()} /api '),
          );
        }
      });
    });
  }

  group('what the leaf shows', () {
    Future<CertificateInfo> shown(TestCertificate certificate) async {
      final server = await TlsServer.start(certificate.serverContext());
      return expectFailure<CertificateUntrusted>(
        await clientFor(settingsFor(server.url())).send(get()),
      ).certificate;
    }

    test('the names it is for', () async {
      final certificate = await shown(TestCertificate.selfSigned);

      expect(certificate.dnsNames, ['localhost']);
      expect(certificate.ipAddresses, [
        InternetAddress.loopbackIPv4.rawAddress,
      ]);
      for (final host in ['127.0.0.1', 'localhost', 'LOCALHOST.']) {
        expect(certificate.isForOtherHost(host), isFalse, reason: host);
      }
      for (final host in ['127.0.0.2', '::1', 'nas.test']) {
        expect(certificate.isForOtherHost(host), isTrue, reason: host);
      }
    });

    test('that it is for another host', () async {
      final certificate = await shown(TestCertificate.leafWrongHost);

      expect(certificate.isForOtherHost('127.0.0.1'), isTrue);
      expect(certificate.isForOtherHost('localhost'), isTrue);
      expect(certificate.isForOtherHost('other.test'), isFalse);
    });

    test('nothing of a host where that cannot be told', () {
      CertificateInfo of(List<String>? names) =>
          CertificateInfo(sha256: '', dnsNames: names);

      expect(of(null).isForOtherHost('nas.test'), isFalse);
      expect(of([]).isForOtherHost('nas.test'), isFalse);
      expect(of(['n*.test']).isForOtherHost('nas.test'), isFalse);
      expect(of(['*.home.test']).isForOtherHost('nas.home.test'), isFalse);
      expect(of(['*.home.test']).isForOtherHost('a.nas.home.test'), isTrue);
      expect(of(['*.home.test']).isForOtherHost('home.test'), isTrue);
    });
  });
}
