library;

import 'package:core/core.dart';

import '../l10n/texts.dart';

final class QbittorrentSessionHandler implements SessionHandler {
  const QbittorrentSessionHandler();

  @override
  ServiceResult<String> login({
    required AuthKind authKind,
    required Credential credential,
    required ServiceHttpClient http,
  }) async {
    final answer = await http.send(
      ServiceRequest(
        HttpMethod.post,
        'api/v2/auth/login',
        body: FormBody({
          'username': credential.username ?? '',
          'password': credential.password ?? '',
        }),
      ),
    );
    return switch (answer) {
      Ok(:final value) => _read(value),
      Err(:final error) => Err(_classify(error)),
    };
  }

  @override
  bool isSessionExpired(ServiceResponse response) => response.statusCode == 403;

  static ServiceFailure _classify(HttpError error) =>
      switch (error.response?.statusCode) {
        401 => const AuthFailed(hint: unauthorizedHint),
        403 => const AuthFailed(hint: signInRefusedHint),
        _ => error.failure,
      };

  static Result<String, ServiceFailure> _read(ServiceResponse response) {
    final text = response.text.trim();
    if (text.startsWith('<')) return const Err(ProxyInterception());
    if (text == 'Fails.') return const Err(AuthFailed());
    final accepted =
        text == 'Ok.' || (response.statusCode == 204 && text.isEmpty);
    if (!accepted) return const Err(WrongService());

    final cookies = [
      for (final header in response.headers['set-cookie'] ?? const <String>[])
        header.split(';').first.trim(),
    ].where(_hasNameAndValue).join('; ');
    return cookies.isEmpty ? const Err(MalformedResponse()) : Ok(cookies);
  }

  static bool _hasNameAndValue(String cookie) {
    final separator = cookie.indexOf('=');
    return separator > 0 && separator < cookie.length - 1;
  }
}
