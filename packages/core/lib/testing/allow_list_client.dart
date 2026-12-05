import 'dart:async';

import '../src/module/result.dart';
import '../src/network/http_error.dart';
import '../src/network/service_http_client.dart';
import '../src/network/service_request.dart';
import '../src/network/service_response.dart';
import 'allow_list.dart';

final class AllowListClient implements ServiceHttpClient {
  AllowListClient(this.allowList, this._inner) : _zone = Zone.current;

  final AllowList allowList;

  final ServiceHttpClient _inner;
  final Zone _zone;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (!allowList.permits(request)) {
      final violation = AllowListViolation(request);
      _zone.handleUncaughtError(violation, StackTrace.current);
      throw violation;
    }
    return _inner.send(request);
  }
}
