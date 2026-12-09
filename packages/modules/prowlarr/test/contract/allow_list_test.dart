import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';

ServiceRequest _send(
  HttpMethod method,
  String path, {
  Map<String, List<String>> query = const {},
  Object? body,
}) => ServiceRequest(
  method,
  'api/v1/$path',
  query: query,
  body: body == null ? null : JsonBody(body),
);

void main() {
  test('permits what is listed', () {
    final listed = [
      for (final path in [
        'system/status',
        'system/task',
        'update',
        'command',
        'health',
        'indexer',
        'indexer/categories',
        'indexerstatus',
        'applications',
        'downloadclient',
        'tag/detail',
      ])
        _send(HttpMethod.get, path),
      for (final type in ['search', 'movie', 'tv', 'audio', 'book'])
        _send(
          HttpMethod.get,
          'search',
          query: {
            'query': ['sintel'],
            'type': [type],
            'categories': ['2000', '5000'],
            'indexerIds': ['1', '2'],
          },
        ),
      for (final offset in ['100', '200', '10000'])
        _send(
          HttpMethod.get,
          'search',
          query: {
            'query': ['sintel'],
            'limit': ['100'],
            'offset': [offset],
          },
        ),
      _send(HttpMethod.post, 'search', body: {'guid': 'g', 'indexerId': 1}),
      _send(
        HttpMethod.post,
        'search',
        body: {'guid': 'g', 'indexerId': 1, 'downloadClientId': 3},
      ),
      _send(
        HttpMethod.post,
        'search/bulk',
        body: [
          {'guid': 'g', 'indexerId': 1},
          {'guid': 'h', 'indexerId': 2},
        ],
      ),
      for (final level in [null, 'info', 'warn', 'error'])
        _send(
          HttpMethod.get,
          'log',
          query: {
            'page': ['1'],
            'pageSize': ['50'],
            'sortKey': ['time'],
            'sortDirection': ['descending'],
            'level': ?level == null ? null : [level],
          },
        ),
      _send(
        HttpMethod.get,
        'indexerstats',
        query: {
          'startDate': ['2026-11-09T00:00:00.000Z'],
          'endDate': ['2026-12-10T00:00:00.000Z'],
        },
      ),
      _send(
        HttpMethod.get,
        'history',
        query: {
          'page': ['1'],
          'pageSize': ['50'],
          'sortKey': ['date'],
          'sortDirection': ['descending'],
          'eventType': ['2'],
          'successful': ['false'],
          'indexerIds': ['1', '2'],
        },
      ),
    ];
    for (final request in listed) {
      expect(allowList.permits(request), isTrue, reason: request.path);
    }
  });

  test('refuses what is not listed', () {
    final unlisted = [
      for (final path in [
        'applications',
        'appprofile',
        'config/host',
        'downloadclient',
        'indexer',
        'indexerproxy',
        'notification',
        'tag',
        'command',
      ])
        for (final method in [HttpMethod.post, HttpMethod.put])
          _send(method, path, body: <String, Object?>{}),
      _send(HttpMethod.delete, 'history/1'),
      _send(HttpMethod.post, 'history', body: <String, Object?>{}),
      _send(HttpMethod.put, 'history', body: <String, Object?>{}),
      _send(HttpMethod.get, 'history/failed'),
      _send(HttpMethod.get, 'history/indexer'),
      _send(
        HttpMethod.get,
        'history',
        query: {
          'includeIndexer': ['true'],
        },
      ),
      _send(
        HttpMethod.get,
        'history',
        query: {
          'eventType': ['9'],
        },
      ),
      _send(
        HttpMethod.get,
        'history',
        query: {
          'successful': ['true'],
        },
      ),
      _send(
        HttpMethod.get,
        'history',
        query: {
          'sortKey': ['id'],
        },
      ),
      _send(HttpMethod.delete, 'indexer/1'),
      _send(HttpMethod.get, 'indexer/1'),
      _send(HttpMethod.get, 'config/host'),
      for (final path in [
        'applications/1',
        'applications/schema',
        'applications/testall',
        'downloadclient/1',
        'downloadclient/schema',
        'downloadclient/test',
        'tag',
        'tag/1',
        'tag/detail/1',
        'indexerproxy',
        'notification',
      ])
        _send(HttpMethod.get, path),
      for (final path in ['applications/1', 'downloadclient/1', 'tag/1'])
        _send(HttpMethod.delete, path),
      for (final path in ['applications/test', 'downloadclient/test'])
        _send(HttpMethod.post, path, body: <String, Object?>{}),
      for (final query in [
        {
          'forceSave': ['true'],
        },
        {
          'page': ['1'],
        },
      ])
        _send(HttpMethod.get, 'applications', query: query),
      _send(
        HttpMethod.post,
        'command',
        body: {'name': 'ApplicationIndexerSync'},
      ),
      _send(
        HttpMethod.post,
        'command',
        body: {
          'name': 'ApplicationIndexerSync',
          'applicationIds': [1],
        },
      ),
      _send(HttpMethod.get, 'log'),
      for (final level in ['debug', 'trace', 'fatal', ''])
        _send(
          HttpMethod.get,
          'log',
          query: {
            'page': ['1'],
            'pageSize': ['50'],
            'sortKey': ['time'],
            'sortDirection': ['descending'],
            'level': [level],
          },
        ),
      _send(
        HttpMethod.get,
        'log',
        query: {
          'page': ['1'],
          'pageSize': ['50'],
          'sortKey': ['id'],
          'sortDirection': ['descending'],
        },
      ),
      _send(HttpMethod.get, 'log/file'),
      _send(HttpMethod.get, 'log/file/prowlarr.txt'),
      _send(HttpMethod.get, 'system/backup'),
      _send(HttpMethod.get, 'update/changes'),
      _send(HttpMethod.get, 'command/1'),
      _send(
        HttpMethod.get,
        'command',
        query: {
          'id': ['1'],
        },
      ),
      for (final method in [HttpMethod.post, HttpMethod.put, HttpMethod.delete])
        for (final path in [
          'system/backup',
          'system/backup/1',
          'system/backup/restore/1',
          'system/restart',
          'system/shutdown',
          'system/task',
          'update',
          'log',
          'log/file',
          'command/1',
        ])
          _send(method, path, body: <String, Object?>{}),
      for (final name in [
        'ApplicationUpdate',
        'Backup',
        'DeleteLogFiles',
        'CheckHealth',
      ])
        _send(HttpMethod.post, 'command', body: {'name': name}),
      _send(HttpMethod.get, 'indexerstats'),
      _send(
        HttpMethod.get,
        'indexerstats',
        query: {
          'startDate': ['2026-11-09T00:00:00.000Z'],
          'endDate': ['2026-12-10T00:00:00.000Z'],
          'indexers': ['1'],
        },
      ),
      for (final method in [HttpMethod.post, HttpMethod.put, HttpMethod.delete])
        _send(
          method,
          'indexerstats',
          query: {
            'startDate': ['2026-11-09T00:00:00.000Z'],
            'endDate': ['2026-12-10T00:00:00.000Z'],
          },
          body: <String, Object?>{},
        ),
      _send(HttpMethod.get, 'search'),
      _send(
        HttpMethod.get,
        'search',
        query: {
          'query': [' '],
        },
      ),
      for (final type in ['music', 'tvsearch', 'Movie', '', 'search,movie'])
        _send(
          HttpMethod.get,
          'search',
          query: {
            'query': ['sintel'],
            'type': [type],
          },
        ),
      for (final (limit, offset) in [
        ('1000', '100'),
        ('0', '100'),
        ('100', '50'),
        ('100', '-100'),
        ('100', '10100'),
        ('', ''),
        ('100,200', '100'),
      ])
        _send(
          HttpMethod.get,
          'search',
          query: {
            'query': ['sintel'],
            'limit': [limit],
            'offset': [offset],
          },
        ),
      _send(
        HttpMethod.get,
        'search',
        query: {
          'query': ['sintel'],
          'page': ['2'],
        },
      ),
      _send(HttpMethod.post, 'search/bulk', body: <Object>[]),
      _send(HttpMethod.post, 'search/bulk', body: <String, Object?>{}),
      _send(
        HttpMethod.post,
        'search/bulk',
        body: {'guid': 'g', 'indexerId': 1},
      ),
      _send(HttpMethod.post, 'search/bulk', body: ['g']),
      _send(
        HttpMethod.post,
        'search/bulk',
        body: [
          {'guid': 'g'},
        ],
      ),
      _send(
        HttpMethod.post,
        'search/bulk',
        body: [
          {'guid': '', 'indexerId': 1},
        ],
      ),
      for (final further in [
        'downloadClientId',
        'DownloadClientId',
        'downloadUrl',
        'magnetUrl',
      ])
        _send(
          HttpMethod.post,
          'search/bulk',
          body: [
            {'guid': 'g', 'indexerId': 1, further: 1},
          ],
        ),
      for (final method in [HttpMethod.get, HttpMethod.put, HttpMethod.delete])
        _send(method, 'search/bulk', body: <Object>[]),
      _send(
        HttpMethod.post,
        'search/bulk',
        query: {
          'downloadClientId': ['1'],
        },
        body: [
          {'guid': 'g', 'indexerId': 1},
        ],
      ),
      _send(HttpMethod.post, 'search', body: <String, Object?>{}),
      _send(HttpMethod.post, 'search', body: {'guid': 'g'}),
      _send(HttpMethod.post, 'search', body: {'guid': '', 'indexerId': 1}),
      for (final further in [
        'downloadUrl',
        'magnetUrl',
        'indexerIds',
        'protocol',
        'DownloadClientId',
        'downloadclientid',
      ])
        _send(
          HttpMethod.post,
          'search',
          body: {'guid': 'g', 'indexerId': 1, further: 1},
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

  test('lists two writes, the grab and the bulk grab', () {
    final writes = allowList.entries.where((e) => e.method != HttpMethod.get);
    expect(writes.map((e) => (e.method, e.path)), [
      (HttpMethod.post, 'api/v1/search'),
      (HttpMethod.post, 'api/v1/search/bulk'),
    ]);
  });
}
