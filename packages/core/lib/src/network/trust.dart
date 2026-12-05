library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../module/service_failure.dart';
import 'certificate_authority.dart';
import 'certificate_info.dart';

final class CertificateRefusal implements Exception {
  const CertificateRefusal(this.failure);

  final ServiceFailure failure;
}

HttpClient newHttpClient({String? certPin, String? customCa}) {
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
    ..findProxy = ((_) => 'DIRECT')
    ..connectionFactory = (url, proxyHost, proxyPort) {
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
