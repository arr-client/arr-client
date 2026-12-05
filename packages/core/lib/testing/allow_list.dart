library;

import '../src/network/service_request.dart';
import 'allowed_request.dart';

export 'allow_list_client.dart';
export 'allow_list_violation.dart';
export 'allowed_request.dart';
export 'body_rule.dart';
export 'param_rule.dart';

final class AllowList {
  AllowList(Iterable<AllowedRequest> entries)
    : entries = List.unmodifiable(entries);

  final List<AllowedRequest> entries;

  static const _forbiddenHeaders = {
    'content-type',
    'host',
    'x-http-method',
    'x-http-method-override',
    'x-method-override',
    'x-original-url',
    'x-rewrite-url',
  };

  bool permits(ServiceRequest request) =>
      !request.headers.keys.any(
        (name) => _forbiddenHeaders.contains(
          name.trim().toLowerCase().replaceAll('_', '-'),
        ),
      ) &&
      entries.any((entry) => entry.permits(request));
}
