library;

import 'package:core/core.dart';

Future<Result<Map<String, String>, HttpError>> csrfHeaders(
  ServiceHttpClient http,
  String path,
) async {
  final answer = await http.send(
    ServiceRequest(HttpMethod.get, 'api/v1/$path'),
  );
  switch (answer) {
    case Err(:final error):
      return Err(error);
    case Ok(:final value):
      final cookies = setCookies(value);
      final token = cookies['XSRF-TOKEN'];
      final secret = cookies['_csrf'];
      return Ok({
        if (token != null && secret != null) ...{
          'Cookie': '_csrf=$secret',
          'X-XSRF-TOKEN': token,
        },
      });
  }
}

Map<String, String> setCookies(ServiceResponse response) {
  final cookies = <String, String>{};
  for (final header in response.headers['set-cookie'] ?? const <String>[]) {
    final pair = header.split(';').first;
    final separator = pair.indexOf('=');
    if (separator <= 0) continue;
    final value = pair.substring(separator + 1).trim();
    if (value.isNotEmpty) {
      cookies[pair.substring(0, separator).trim()] = value;
    }
  }
  return cookies;
}
