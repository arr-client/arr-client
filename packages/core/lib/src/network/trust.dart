/// Which certificates an instance accepts (research R4).
///
/// An https connection is opened here and handed to [HttpClient] only once its
/// certificate has been accepted, so that no byte of a request, and with it no
/// credential, reaches a server before that.
///
/// A certificate is accepted if it passes the usual validation of the chain,
/// host name and dates, or else if it is the one the user accepted. A pin only
/// adds a certificate: it never refuses a valid one.
///
/// `badCertificateCallback` of [HttpClient] would not do: it may be given an
/// issuer instead of the leaf, which a pin must not be compared with.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../module/service_failure.dart';
import 'certificate_authority.dart';
import 'certificate_info.dart';

/// A server's certificate was not accepted. Nothing was written to the
/// connection, which is closed.
final class CertificateRefusal implements Exception {
  /// Creates a [CertificateRefusal].
  const CertificateRefusal(this.failure);

  /// A [CertificateUntrusted] or [CertificateChanged] of the leaf certificate.
  final ServiceFailure failure;
}

/// A client whose https connections are all checked: a certificate must be
/// valid for the host under the system's roots and [customCa], or be the one
/// [certPin] names.
///
/// Its connections are pooled, so it must not be used for settings with another
/// pin or authority. It uses no proxy.
///
/// Throws a [TlsException] if [customCa] cannot be read and there is no
/// [certPin]. With one, such an authority adds nothing.
HttpClient newHttpClient({String? certPin, String? customCa}) {
  // Null is the default context, with the system's roots.
  SecurityContext? context;
  if (customCa != null) {
    try {
      context = SecurityContext(withTrustedRoots: true)
        ..setTrustedCertificatesBytes(utf8.encode(customCa));
    } on TlsException {
      if (certPin == null) rethrow;
    }
  }
  return HttpClient()
    ..idleTimeout = const Duration(seconds: 3)
    // The default takes a proxy from the environment.
    ..findProxy = ((_) => 'DIRECT')
    ..connectionFactory = (url, proxyHost, proxyPort) {
      // The line above rules this out. Through a tunnel, TLS would start only
      // after this function, unchecked.
      if (proxyHost != null) {
        throw const SocketException('Proxies are not supported');
      }
      return url.isScheme('https')
          ? _connectSecurely(url, context, certPin)
          : Socket.startConnect(url.host, url.port);
    };
}

Future<ConnectionTask<Socket>> _connectSecurely(
  Uri url,
  SecurityContext? context,
  String? certPin,
) async {
  var chainFailed = false;
  final task = await SecureSocket.startConnect(
    url.host,
    url.port,
    context: context,
    // Called if the chain, host name or dates do not pass. The handshake is let
    // through so that the leaf can be read, as this is given whichever
    // certificate of the chain failed. The socket is destroyed below unless the
    // certificate is accepted, before anything is written.
    onBadCertificate: (_) {
      chainFailed = true;
      return true;
    },
  );
  var cancelled = false;
  final checked = task.socket.then<Socket>((socket) {
    final leaf = socket.peerCertificate;
    final info = leaf == null ? null : _describe(leaf);
    final accepted = info != null && (!chainFailed || info.sha256 == certPin);
    if (accepted && !cancelled) return socket;

    socket.destroy();
    if (cancelled) throw const SocketException('Connection cancelled');
    if (info == null) throw const HandshakeException('No certificate');
    throw CertificateRefusal(
      certPin == null ? CertificateUntrusted(info) : CertificateChanged(info),
    );
  });
  return ConnectionTask.fromSocket(checked, () {
    // The task cannot stop a handshake under way: its socket is dropped above.
    cancelled = true;
    task.cancel();
  });
}

CertificateInfo _describe(X509Certificate certificate) {
  final names = readSubjectAltNames(certificate.der);
  return CertificateInfo(
    sha256: sha256.convert(certificate.der).toString(),
    subject: certificate.subject,
    issuer: certificate.issuer,
    notBefore: certificate.startValidity,
    notAfter: certificate.endValidity,
    dnsNames: names?.dnsNames,
    ipAddresses: names?.ipAddresses,
  );
}
