library;

import 'package:core/core.dart';

import '../l10n/texts.dart';

const logLimit = 16 * 1024 * 1024;

final class QbittorrentApi {
  const QbittorrentApi(this._context);

  final InstanceContext _context;

  ServiceResult<String> appVersion() => _read('app/version');

  ServiceResult<String> webapiVersion() => _read('app/webapiVersion');

  ServiceResult<String> buildInfo() => _read('app/buildInfo');

  ServiceResult<String> mainLog() => _read(
    'log/main',
    maxBytes: logLimit,
    query: {
      'normal': ['true'],
      'info': ['true'],
      'warning': ['true'],
      'critical': ['true'],
      'last_known_id': ['-1'],
    },
  );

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
    int maxBytes = ResponseLimit.api,
  }) async {
    final answer = await _context.http.send(
      ServiceRequest(
        HttpMethod.get,
        'api/v2/$path',
        query: query,
        maxBytes: maxBytes,
      ),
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
