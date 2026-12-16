library;

import 'package:core/core.dart';

import 'csrf.dart';
import 'refusals.dart';

final class SeerrApi {
  const SeerrApi(this._context);

  final InstanceContext _context;

  Future<Result<ServiceResponse, HttpError>> read(
    String path, {
    Map<String, List<String>> query = const {},
    Duration? timeout,
  }) async {
    final answer = await _context.http.send(
      ServiceRequest(
        HttpMethod.get,
        'api/v1/$path',
        query: query,
        timeout: timeout,
      ),
    );
    if (answer case Ok(:final value) when value.text.startsWith('<')) {
      return Err(HttpError(const ProxyInterception(), response: value));
    }
    return answer;
  }

  ServiceResult<Map<String, Object?>> readObject(String path) async =>
      switch (await read(path)) {
        Err(:final error) => Err(error.failure),
        Ok(:final value) => switch (jsonObjectOf(value)) {
          final object? => Ok(object),
          null => const Err(MalformedResponse()),
        },
      };

  Future<Result<ServiceResponse, HttpError>> write(
    HttpMethod method,
    String path, {
    Object? body,
  }) async {
    final Map<String, String> headers;
    switch (await csrfHeaders(_context.http, 'auth/me')) {
      case Ok(:final value):
        headers = value;
      case Err(:final error):
        return Err(error);
    }
    final answer = await _context.http.send(
      ServiceRequest(
        method,
        'api/v1/$path',
        headers: headers,
        body: body == null ? null : JsonBody(body),
      ),
    );
    if (answer case Err(error: HttpError(:final response?))) {
      if (isCsrfRefusal(response)) {
        return Err(HttpError(const WritesRefused(), response: response));
      }
      if (response.statusCode == 401) {
        return Err(HttpError(const Forbidden(), response: response));
      }
    }
    return answer;
  }
}
