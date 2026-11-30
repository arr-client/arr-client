import 'dart:io';

/// The leaf certificate a server presented.
final class CertificateInfo {
  /// Creates a [CertificateInfo].
  const CertificateInfo({
    required this.sha256,
    this.subject,
    this.issuer,
    this.notBefore,
    this.notAfter,
    this.dnsNames,
    this.ipAddresses,
  });

  /// The fingerprint, as stored in `Instance.certPin`: 64 lower-case hex digits.
  final String sha256;

  /// Whom the certificate names.
  final String? subject;

  /// Who signed it.
  final String? issuer;

  /// Start of validity.
  final DateTime? notBefore;

  /// End of validity.
  final DateTime? notAfter;

  /// The DNS names it is for, from its subject alternative names. Null if they
  /// were not read.
  final List<String>? dnsNames;

  /// The IP addresses it is for, each as its bytes. Null if not read.
  final List<List<int>>? ipAddresses;

  /// Whether it is certainly not for [host], a name or an address as `Uri.host`
  /// gives it. False where that cannot be told, so that nothing is claimed of a
  /// certificate that TLS may read otherwise.
  bool isForOtherHost(String host) {
    // An escaped name or an address with a zone.
    if (host.isEmpty || host.contains('%')) return false;
    final address = InternetAddress.tryParse(host);
    if (address != null) {
      // An address is looked for among the addresses only.
      final wanted = address.rawAddress.join('.');
      return ipAddresses?.every((other) => other.join('.') != wanted) ?? false;
    }
    final names = dnsNames;
    // Without DNS names TLS may go by the common name instead.
    if (names == null || names.isEmpty) return false;
    String plain(String name) =>
        name.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    final wanted = plain(host);
    final dot = wanted.indexOf('.');
    return names.map(plain).every((name) {
      if (name == wanted) return false;
      // A whole first label may be left open.
      if (name.startsWith('*.')) {
        return dot < 0 || name.substring(1) != wanted.substring(dot);
      }
      // Another use of `*` is left to TLS.
      return !name.contains('*');
    });
  }
}
