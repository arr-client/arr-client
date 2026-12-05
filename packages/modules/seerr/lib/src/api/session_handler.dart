library;

import 'package:core/core.dart';

import 'csrf.dart';
import 'refusals.dart';

const _sessionCookie = 'connect.sid';

final class SeerrSessionHandler implements SessionHandler {
  const SeerrSessionHandler();

  @override
  ServiceResult<String> login({
    required AuthKind authKind,
    required Credential credential,
    required ServiceHttpClient http,
  }) async {
    final (path, name) = switch (authKind) {
      AuthKind.userPassword => ('auth/local', 'email'),
      AuthKind.mediaServerAccount => ('auth/jellyfin', 'username'),
      AuthKind.apiKey || AuthKind.none => throw ArgumentError.value(
        authKind,
        'authKind',
        'has no sign-in',
      ),
    };
    final Map<String, String> headers;
    switch (await csrfHeaders(http, 'settings/public')) {
      case Ok(:final value):
        headers = value;
      case Err(:final error):
        return Err(error.failure);
    }
    final answer = await http.send(
      ServiceRequest(
        HttpMethod.post,
        'api/v1/$path',
        headers: headers,
        body: JsonBody({
          name: credential.username ?? '',
          'password': credential.password ?? '',
        }),
      ),
    );
    switch (answer) {
      case Err(:final error):
        return Err(_classify(error));
      case Ok(:final value):
        final session = setCookies(value)[_sessionCookie];
        return session == null
            ? const Err(MalformedResponse())
            : Ok('$_sessionCookie=$session');
    }
  }

  @override
  bool isSessionExpired(ServiceResponse response) =>
      response.statusCode == 401 || isNoPermission(response);

  static ServiceFailure _classify(HttpError error) {
    final response = error.response;
    if (response == null) return error.failure;
    if (isCsrfRefusal(response)) return const WritesRefused();
    return switch (response.statusCode) {
      401 || 403 => const AuthFailed(),
      _ => error.failure,
    };
  }
}
