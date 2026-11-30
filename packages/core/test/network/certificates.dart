/// The certificates in `certs/`, recreated by `certs/generate.sh`.
///
/// `leaf*` are signed by [TestCertificate.ca]; `selfSigned*` sign themselves.
library;

import 'dart:convert';
import 'dart:io';

/// One certificate file and the SHA-256 of its DER form.
enum TestCertificate {
  ca('ca', '16e5dc835a6431a2a38a8a20086a12a4141fd52ada0abc0a9be0ee1c94e9add9'),
  otherCa(
    'other_ca',
    'ab62cd6c91692d53d88b68f1c8734d7969da48a38123bf7544a3a75ff7a79275',
  ),
  leaf(
    'leaf',
    '7086886a12668c89658a9423a57e475a8250f30128d02b215ed2652c5385ed75',
  ),
  leafRenewed(
    'leaf_renewed',
    'd8148b81806c41598c9674bdcc395dc7f5c6c969436566c7e73c1e03441c88ce',
  ),
  leafWrongHost(
    'leaf_wrong_host',
    '24d748f5484daf55d06516422314daaa2131ada1b87404b927201460af999036',
  ),
  leafExpired(
    'leaf_expired',
    '828b016f2f315759574c864e26196ba1be7dec89ca0cc32189decca23848f009',
  ),
  selfSigned(
    'self_signed',
    'bfdcef9e5018ee2c03c2ee622ed9deea2e37e5a058ea2d17360842fcd7ab61e7',
  ),
  selfSignedOther(
    'self_signed_other',
    '7818468aa9633e86d39a16622cf821fcaf2778814bcddd005a9caede48097ea5',
  ),

  chainCa(
    'chain_ca',
    '822b80f3d60ae4a50f0fbf13c6a074385fdeac8e3914b8a6ae77b469d2f59b3d',
  ),
  intermediate(
    'int',
    '7b53824d19fec22f825e61a0c489904cf209424613ad552c180c6309517d94d3',
  ),
  intermediateExpired(
    'int_expired',
    'e45514cb3272f07d1f041392af3a60df799c60f591018ea2696777987cdcb59c',
  ),
  intermediateNotCa(
    'int_not_ca',
    'f548f4966ea1f76be81bc0d67324b40cc2f7affdf21aeb1a07542b34627d1d24',
  ),
  intermediateImpostor(
    'int_impostor',
    'a732535d841014f6f1a721e26f4dbfdf48300f643163a62e008adf906928505a',
  ),

  /// Signed by [intermediate], and in order.
  leafChain(
    'leaf_chain',
    '573323b195e011e86d04126014c48efa7a821ca3425de2ba04d52b4e4d63442c',
  ),

  /// Not valid yet.
  leafFuture(
    'leaf_future',
    '24489c514a786fa10ffaeb6028f128c2c0ce8f2b59f2820597d0146aaec717e5',
  ),
  leafExpiredIntermediate(
    'leaf_expired_intermediate',
    'a52e410b601e9eb05e96187f4d89c40ce7e9b8d644b672b94704ea73cac73ae8',
  ),
  leafNotCaIntermediate(
    'leaf_not_ca_intermediate',
    '0e22aab14ebe7251a8829cebf007ecaaed6b0987f6539d6a0cc9e3461aca21e3',
  ),

  /// Expired, and for another host.
  selfSignedStale(
    'self_signed_stale',
    '8f60b00af7dd38ed7e2e9b23a7c586453777013e4f17c5f1b516272aa114fade',
  );

  const TestCertificate(this.file, this.sha256);

  final String file;
  final String sha256;

  // Tests run in the package's directory.
  static const _directory = 'test/network/certs';

  String get pem => File('$_directory/$file.pem').readAsStringSync();

  /// What a server presenting this certificate needs. With [withCa], it also
  /// sends the issuing authority; [chain] is sent after the certificate.
  SecurityContext serverContext({
    bool withCa = false,
    List<TestCertificate> chain = const [],
  }) => SecurityContext()
    ..useCertificateChainBytes(
      utf8.encode(
        [this, if (withCa) ca, ...chain].map((sent) => sent.pem).join(),
      ),
    )
    ..usePrivateKey('$_directory/$file.key');
}
