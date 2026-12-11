library;

import 'package:core/core.dart';

import '../l10n/texts.dart';

final class QbittorrentApi {
  const QbittorrentApi(this._context);

  final InstanceContext _context;

  ServiceResult<String> appVersion() => _read('app/version');

  ServiceResult<String> maindata(int rid) => _read(
    'sync/maindata',
    query: {
      'rid': ['$rid'],
    },
  );

  ServiceResult<String> properties(String hash) => _read(
    'torrents/properties',
    query: {
      'hash': [hash],
    },
  );

  ServiceResult<String> files(String hash) => _read(
    'torrents/files',
    query: {
      'hash': [hash],
    },
  );

  ServiceResult<String> trackers(String hash) => _read(
    'torrents/trackers',
    query: {
      'hash': [hash],
    },
  );

  ServiceResult<String> _read(
    String path, {
    Map<String, List<String>> query = const {},
  }) async {
    final answer = await _context.http.send(
      ServiceRequest(HttpMethod.get, 'api/v2/$path', query: query),
    );
    switch (answer) {
      case Err(:final error):
        return Err(_classify(error));
      case Ok(:final value):
        final text = value.text.trim();
        return text.startsWith('<') ? const Err(ProxyInterception()) : Ok(text);
    }
  }

  ServiceFailure _classify(HttpError error) {
    final status = error.response?.statusCode;
    return switch (error.failure) {
      AuthFailed() when status == 401 => AuthFailed(
        hint: unauthorizedHint,
        authKind: _context.instance.authKind,
      ),
      Forbidden() when _context.instance.authKind == AuthKind.apiKey =>
        const AuthFailed(authKind: AuthKind.apiKey),
      final failure => failure,
    };
  }
}
