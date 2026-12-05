import '../src/network/service_request.dart';

final class AllowListViolation extends Error {
  AllowListViolation(this.request);

  final ServiceRequest request;

  @override
  String toString() =>
      'Request not in the allow-list: ${request.method.name.toUpperCase()} '
      '"${request.path}", query parameters ${request.query.keys.toList()}, '
      'headers ${request.headers.keys.toList()}, '
      'body ${request.body.runtimeType}';
}
