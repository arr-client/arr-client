import 'dart:io';

final class CertificateInfo {
  const CertificateInfo({
    required this.sha256,
    this.subject,
    this.issuer,
    this.notBefore,
    this.notAfter,
    this.dnsNames,
    this.ipAddresses,
  });

  final String sha256;

  final String? subject;

  final String? issuer;

  final DateTime? notBefore;

  final DateTime? notAfter;

  final List<String>? dnsNames;

  final List<List<int>>? ipAddresses;

  bool isForOtherHost(String host) {
    if (host.isEmpty || host.contains('%')) return false;
    final address = InternetAddress.tryParse(host);
    if (address != null) {
      final wanted = address.rawAddress.join('.');
      return ipAddresses?.every((other) => other.join('.') != wanted) ?? false;
    }
    final names = dnsNames;
    if (names == null || names.isEmpty) return false;
    String plain(String name) =>
        name.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    final wanted = plain(host);
    final dot = wanted.indexOf('.');
    return names.map(plain).every((name) {
      if (name == wanted) return false;
      if (name.startsWith('*.')) {
        return dot < 0 || name.substring(1) != wanted.substring(dot);
      }
      return !name.contains('*');
    });
  }
}
