library;

import 'package:core/core.dart';

import 'csrf.dart';
import 'refusals.dart';

const _sessionCookie = 'connect.sid';

final class SeerrSessionHandler implements SessionHandler, QuickConnectHandler {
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
      AuthKind.apiKey || AuthKind.quickConnect || AuthKind.none =>
        throw ArgumentError.value(authKind, 'authKind', 'has no sign-in'),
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

  static const _quickConnect = 'api/v1/auth/jellyfin/quickconnect';

  static final _secret = RegExp(r'^[A-Fa-f0-9]{8,128}$');

  @override
  Future<Result<QuickConnectCode, QuickConnectFailure>> start(
    ServiceHttpClient http,
  ) async {
    final Map<String, String> headers;
    switch (await csrfHeaders(http, 'settings/public')) {
      case Ok(:final value):
        headers = value;
      case Err(:final error):
        return Err(QuickConnectNetwork(error.failure));
    }
    final answer = await http.send(
      ServiceRequest(
        HttpMethod.post,
        '$_quickConnect/initiate',
        headers: headers,
      ),
    );
    switch (answer) {
      case Err(:final error):
        final response = error.response;
        if (response == null) return Err(QuickConnectNetwork(error.failure));
        if (isCsrfRefusal(response)) {
          return const Err(QuickConnectNetwork(WritesRefused()));
        }
        return Err(switch (response.statusCode) {
          404 => const QuickConnectUnsupported(),
          403 => _refusal(response),
          500 => const QuickConnectUnavailable(),
          _ => QuickConnectNetwork(error.failure),
        });
      case Ok(:final value):
        final body = jsonObjectOf(value);
        final code = body?['code'];
        final secret = body?['secret'];
        if (code is! String ||
            code.isEmpty ||
            secret is! String ||
            !_secret.hasMatch(secret)) {
          return const Err(QuickConnectMalformed());
        }
        return Ok(QuickConnectCode(code: code, secret: secret));
    }
  }

  @override
  Future<Result<bool, QuickConnectFailure>> isApproved(
    ServiceHttpClient http,
    QuickConnectCode code,
  ) async {
    final answer = await http.send(
      ServiceRequest(
        HttpMethod.get,
        '$_quickConnect/check',
        query: {
          'secret': [code.secret],
        },
      ),
    );
    switch (answer) {
      case Err(:final error):
        return Err(switch (error.response?.statusCode) {
          404 => const QuickConnectExpired(),
          400 => const QuickConnectMalformed(),
          _ => QuickConnectNetwork(error.failure),
        });
      case Ok(:final value):
        return switch (jsonObjectOf(value)?['authenticated']) {
          final bool approved => Ok(approved),
          _ => const Err(QuickConnectMalformed()),
        };
    }
  }

  @override
  Future<Result<String, QuickConnectFailure>> complete(
    ServiceHttpClient http,
    QuickConnectCode code,
  ) async {
    final Map<String, String> headers;
    switch (await csrfHeaders(http, 'settings/public')) {
      case Ok(:final value):
        headers = value;
      case Err(:final error):
        return Err(QuickConnectNetwork(error.failure));
    }
    final answer = await http.send(
      ServiceRequest(
        HttpMethod.post,
        '$_quickConnect/authenticate',
        headers: headers,
        body: JsonBody({'secret': code.secret}),
      ),
    );
    switch (answer) {
      case Err(:final error):
        final response = error.response;
        if (response == null) return Err(QuickConnectNetwork(error.failure));
        if (isCsrfRefusal(response)) {
          return const Err(QuickConnectNetwork(WritesRefused()));
        }
        return Err(switch (response.statusCode) {
          403 => _refusal(response),
          404 => const QuickConnectExpired(),
          _ => QuickConnectNetwork(error.failure),
        });
      case Ok(:final value):
        final session = setCookies(value)[_sessionCookie];
        return session == null
            ? const Err(QuickConnectMalformed())
            : Ok('$_sessionCookie=$session');
    }
  }

  static QuickConnectFailure _refusal(ServiceResponse response) {
    final message = jsonObjectOf(response)?['message'];
    if (message is! String) return const QuickConnectRefused();
    if (message == 'Access denied.') return const QuickConnectDenied();
    if (message.contains('only supported by Jellyfin')) {
      return const QuickConnectNotJellyfin();
    }
    return const QuickConnectRefused();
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
