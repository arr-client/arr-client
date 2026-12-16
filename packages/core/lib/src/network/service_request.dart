import 'http_method.dart';
import 'request_body.dart';
import 'response_limit.dart';

final class ServiceRequest {
  ServiceRequest(
    this.method,
    this.path, {
    this.query = const {},
    this.headers = const {},
    this.body,
    this.timeout,
    this.maxBytes = ResponseLimit.api,
    this.refusalIsLocal = false,
  }) {
    if (!_staysUnderAddress(path)) {
      throw ArgumentError('Not a relative path', 'path');
    }
  }

  final HttpMethod method;

  final String path;

  final Map<String, List<String>> query;

  final Map<String, String> headers;

  final RequestBody? body;

  final Duration? timeout;

  final int maxBytes;

  final bool refusalIsLocal;

  static bool _staysUnderAddress(String path) {
    final segments = path.split('/');
    return !path.startsWith('/') &&
        !path.contains(RegExp(r'[?#\\]')) &&
        !segments.first.contains(':') &&
        !segments.any((segment) => segment == '.' || segment == '..');
  }
}
