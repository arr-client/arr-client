import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';

Map<String, List<String>> _log({String lastKnownId = '12'}) => {
  'normal': ['true'],
  'info': ['true'],
  'warning': ['true'],
  'critical': ['true'],
  'last_known_id': [lastKnownId],
};

const _credentials = {'username': 'u', 'password': 'p'};

ServiceRequest _request(
  HttpMethod method,
  String path, {
  Map<String, List<String>> query = const {},
  RequestBody? body,
}) => ServiceRequest(method, 'api/v2/$path', query: query, body: body);

void main() {
  test('permits the reads and the login', () {
    final listed = [
      _request(HttpMethod.get, 'app/version'),
      _request(HttpMethod.get, 'app/webapiVersion'),
      _request(HttpMethod.get, 'app/buildInfo'),
      _request(HttpMethod.get, 'log/main', query: _log()),
      _request(HttpMethod.get, 'log/main', query: _log(lastKnownId: '-1')),
      _request(
        HttpMethod.get,
        'sync/maindata',
        query: {
          'rid': ['0'],
        },
      ),
      for (final path in ['properties', 'files', 'trackers'])
        _request(
          HttpMethod.get,
          'torrents/$path',
          query: {
            'hash': ['abcdef0000000000000000000000000000000001'],
          },
        ),
      _request(
        HttpMethod.post,
        'auth/login',
        body: const FormBody(_credentials),
      ),
    ];
    for (final request in listed) {
      expect(allowList.permits(request), isTrue, reason: request.path);
    }
  });

  test('refuses everything that changes the client', () {
    final writes = [
      'app/deleteAPIKey',
      'app/rotateAPIKey',
      'app/setPreferences',
      'app/shutdown',
      'auth/logout',
      'torrents/add',
      'torrents/addTrackers',
      'torrents/editTracker',
      'torrents/removeTrackers',
      'torrents/filePrio',
      'torrents/reannounce',
      'torrents/rename',
      'torrents/renameFile',
      'torrents/setLocation',
      'torrents/delete',
      'torrents/pause',
      'torrents/recheck',
      'torrents/resume',
      'torrents/setCategory',
      'torrents/setDownloadLimit',
      'torrents/setForceStart',
      'torrents/start',
      'torrents/stop',
      'transfer/setDownloadLimit',
      'transfer/toggleSpeedLimitsMode',
    ];
    final unlisted = [
      for (final path in writes) ...[
        _request(HttpMethod.get, path),
        _request(HttpMethod.post, path),
        _request(
          HttpMethod.post,
          path,
          body: const FormBody({'hashes': 'all'}),
        ),
      ],
      _request(HttpMethod.get, 'torrents/info'),
      _request(HttpMethod.get, 'log/clear'),
      _request(HttpMethod.post, 'log/clear'),
      _request(HttpMethod.get, 'log/peers', query: _log()),
      _request(HttpMethod.post, 'log/main', query: _log()),
      _request(HttpMethod.get, 'log/main'),
      _request(
        HttpMethod.get,
        'log/main',
        query: {
          ..._log(),
          'x': ['1'],
        },
      ),
      for (final kind in ['normal', 'info', 'warning', 'critical'])
        _request(
          HttpMethod.get,
          'log/main',
          query: {
            ..._log(),
            kind: ['false'],
          },
        ),
      _request(HttpMethod.post, 'app/buildInfo'),
      _request(
        HttpMethod.get,
        'app/buildInfo',
        query: {
          'x': ['1'],
        },
      ),

      for (final path in ['properties', 'files', 'trackers']) ...[
        _request(HttpMethod.get, 'torrents/$path'),
        _request(
          HttpMethod.get,
          'torrents/$path',
          query: {
            'hash': ['abc'],
            'hashes': ['abc'],
          },
        ),
        _request(
          HttpMethod.post,
          'torrents/$path',
          query: {
            'hash': ['abc'],
          },
        ),
        _request(
          HttpMethod.post,
          'torrents/$path',
          body: const FormBody({'hash': 'abc'}),
        ),
        _request(
          HttpMethod.delete,
          'torrents/$path',
          query: {
            'hash': ['abc'],
          },
        ),
      ],
      for (final path in ['webseeds', 'pieceStates', 'pieceHashes', 'export'])
        _request(
          HttpMethod.get,
          'torrents/$path',
          query: {
            'hash': ['abc'],
          },
        ),
      _request(HttpMethod.get, 'sync/maindata'),
      _request(
        HttpMethod.post,
        'sync/maindata',
        query: {
          'rid': ['0'],
        },
      ),
      _request(
        HttpMethod.get,
        'sync/maindata',
        query: {
          'rid': ['0'],
          'hashes': ['abc'],
        },
      ),
      _request(
        HttpMethod.get,
        'sync/torrentPeers',
        query: {
          'hash': ['abc'],
          'rid': ['0'],
        },
      ),
      _request(HttpMethod.delete, 'sync/maindata'),
      _request(HttpMethod.get, 'app/preferences'),
      _request(
        HttpMethod.get,
        'torrents/info',
        query: {
          'hashes': ['abc'],
        },
      ),
      _request(
        HttpMethod.get,
        'auth/login',
        query: {
          'username': ['u'],
          'password': ['p'],
        },
      ),
      _request(HttpMethod.post, 'auth/login'),
      _request(
        HttpMethod.post,
        'auth/login',
        body: const JsonBody(_credentials),
      ),
      _request(
        HttpMethod.post,
        'auth/login',
        body: const FormBody({..._credentials, 'json': '{}'}),
      ),
    ];
    for (final request in unlisted) {
      expect(
        allowList.permits(request),
        isFalse,
        reason: '${request.method.name} ${request.path}',
      );
    }
  });

  test('refuses a hash that is not 40 or 64 hexadecimal characters', () {
    final bad = [
      '',
      'all',
      'abc',
      '../x',
      'g' * 40,
      'a' * 39,
      'a' * 41,
      'a' * 63,
      'a' * 65,
      '${'a' * 40}&x=1',
      '${'a' * 40}\n',
    ];
    for (final path in ['properties', 'files', 'trackers']) {
      for (final hash in bad) {
        expect(
          allowList.permits(
            _request(
              HttpMethod.get,
              'torrents/$path',
              query: {
                'hash': [hash],
              },
            ),
          ),
          isFalse,
          reason: '$path "$hash"',
        );
      }
      for (final hash in ['a' * 40, 'A' * 64]) {
        expect(
          allowList.permits(
            _request(
              HttpMethod.get,
              'torrents/$path',
              query: {
                'hash': [hash],
              },
            ),
          ),
          isTrue,
        );
      }
    }
  });

  test('lists nothing but reads and the login', () {
    for (final entry in allowList.entries) {
      switch (entry.requestClass) {
        case RequestClass.read:
          expect(entry.method, HttpMethod.get, reason: entry.path);
        case RequestClass.authentication:
          expect(entry.path, 'api/v2/auth/login');
        case RequestClass.write:
          fail('A write is listed: ${entry.path}');
      }
    }
  });
}
