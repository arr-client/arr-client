import 'dart:convert';
import 'dart:typed_data';

final class ServiceResponse {
  const ServiceResponse({
    required this.statusCode,
    required this.bytes,
    this.headers = const {},
  });

  final int statusCode;

  final Map<String, List<String>> headers;

  final Uint8List bytes;

  String get text => utf8.decode(bytes, allowMalformed: true);
}
