import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';

const _writable = {
  'blocklist',
  'collection',
  'command',
  'history',
  'manualimport',
  'movie',
  'moviefile',
  'queue',
  'release',
};

ServiceRequest _send(
  HttpMethod method,
  String path, {
  Map<String, List<String>> query = const {},
  Object? body,
}) => ServiceRequest(
  method,
  'api/v3/$path',
  query: query,
  body: body == null ? null : JsonBody(body),
);

void main() {
  test('permits reading the naming settings and nothing else of them', () {
    ServiceRequest naming(
      HttpMethod method, {
      String path = 'config/naming',
      Map<String, List<String>> query = const {},
    }) => ServiceRequest(method, 'api/v3/$path', query: query);

    expect(allowList.permits(naming(HttpMethod.get)), isTrue);
    final refused = [
      naming(HttpMethod.put),
      naming(HttpMethod.post),
      naming(HttpMethod.delete),
      naming(HttpMethod.put, path: 'config/naming/1'),
      naming(HttpMethod.get, path: 'config/naming/1'),
      naming(HttpMethod.get, path: 'config/host'),
      naming(
        HttpMethod.get,
        query: {
          'renameFiles': ['true'],
        },
      ),
    ];
    for (final request in refused) {
      expect(
        allowList.permits(request),
        isFalse,
        reason: '${request.method.name} ${request.path} ${request.query}',
      );
    }
  });

  test('permits what is listed', () {
    final listed = [
      _send(
        HttpMethod.get,
        'queue',
        query: {
          'includeUnknownMovieItems': ['true'],
        },
      ),
      _send(
        HttpMethod.post,
        'command',
        body: {
          'name': 'MoviesSearch',
          'movieIds': [1],
        },
      ),
      _send(
        HttpMethod.delete,
        'movie/1',
        query: {
          'deleteFiles': ['true'],
          'addImportExclusion': ['false'],
        },
      ),
      for (final buster in ['h', 'lastWrite'])
        _send(
          HttpMethod.get,
          'mediacover/1/poster.jpg',
          query: {
            buster: ['1'],
          },
        ),
    ];
    for (final request in listed) {
      expect(allowList.permits(request), isTrue, reason: request.path);
    }
  });

  Map<String, Object?> addBody() => {
    'tmdbId': 10378,
    'rootFolderPath': '/movies',
    'qualityProfileId': 1,
    'addOptions': {'monitor': 'movieOnly', 'searchForMovie': false},
  };

  test('permits an add, with a path only as a field of the body', () {
    expect(
      allowList.permits(_send(HttpMethod.post, 'movie', body: addBody())),
      isTrue,
    );
    expect(
      allowList.permits(
        _send(
          HttpMethod.post,
          'movie',
          body: {...addBody(), 'path': '/movies/Sintel'},
        ),
      ),
      isTrue,
    );
    expect(
      allowList.permits(
        _send(
          HttpMethod.post,
          'movie',
          query: {
            'path': ['/movies/Sintel'],
          },
          body: addBody(),
        ),
      ),
      isFalse,
    );
  });

  test('refuses an add that lacks what an add needs', () {
    for (final field in addBody().keys) {
      final body = addBody()..remove(field);
      expect(
        allowList.permits(_send(HttpMethod.post, 'movie', body: body)),
        isFalse,
        reason: field,
      );
    }
    expect(
      allowList.permits(
        _send(
          HttpMethod.post,
          'movie',
          body: {...addBody(), 'addOptions': <String, Object?>{}},
        ),
      ),
      isFalse,
    );
    expect(
      allowList.permits(
        _send(HttpMethod.post, 'movie', body: <String, Object?>{}),
      ),
      isFalse,
    );
  });

  test('refuses what is not listed', () {
    final unlisted = [
      for (final path in [
        'config/host',
        'customformat',
        'downloadclient',
        'indexer',
        'notification',
        'qualityprofile',
        'rootfolder',
        'tag',
      ])
        for (final method in [HttpMethod.post, HttpMethod.put])
          _send(method, path, body: <String, Object?>{}),
      _send(HttpMethod.delete, 'rootfolder/1'),
      _send(HttpMethod.put, 'qualitydefinition/1', body: <String, Object?>{}),
      _send(HttpMethod.post, 'system/restart'),
      for (final name in [
        'ApplicationUpdate',
        'Backup',
        'CheckHealth',
        'RescanMovie',
        'MoviesSearch',
      ])
        _send(HttpMethod.post, 'command', body: {'name': name}),
      _send(
        HttpMethod.post,
        'command',
        body: {'name': 'ManualImport', 'files': <Object>[]},
      ),
      for (final empty in [null, <int>[]]) ...[
        _send(
          HttpMethod.post,
          'command',
          body: {'name': 'MoviesSearch', 'movieIds': empty},
        ),
        _send(
          HttpMethod.post,
          'command',
          body: {'name': 'RefreshMovie', 'movieIds': empty},
        ),
      ],
      _send(
        HttpMethod.post,
        'command',
        body: {'name': 'RescanMovie', 'movieId': null},
      ),
      _send(
        HttpMethod.get,
        'release',
        query: {
          'movieId': [''],
        },
      ),
      _send(
        HttpMethod.delete,
        'queue/bulk',
        query: {
          'removeFromClient': ['true'],
          'blocklist': ['false'],
        },
        body: {'ids': <int>[]},
      ),
      _send(HttpMethod.delete, 'movie/1'),
      _send(
        HttpMethod.delete,
        'movie/1',
        query: {
          'deleteFiles': ['false'],
        },
      ),
      _send(
        HttpMethod.delete,
        'movie/1',
        query: {
          'deleteFiles': ['false'],
          'addImportListExclusion': ['true'],
        },
      ),
      _send(HttpMethod.get, 'queue'),
    ];
    for (final request in unlisted) {
      expect(
        allowList.permits(request),
        isFalse,
        reason: '${request.method.name} ${request.path}',
      );
    }
  });

  test('permits the three whole library commands by name alone', () {
    for (final name in ['RefreshMovie', 'RssSync', 'MissingMoviesSearch']) {
      expect(
        allowList.permits(
          _send(HttpMethod.post, 'command', body: {'name': name}),
        ),
        isTrue,
        reason: name,
      );
      for (final extra in [
        {'path': '/data/movies'},
        {'monitored': true},
        {'movieIds': <int>[]},
        {'rootFolderPath': '/data'},
        {'files': <int>[]},
      ]) {
        expect(
          allowList.permits(
            _send(HttpMethod.post, 'command', body: {'name': name, ...extra}),
          ),
          isFalse,
          reason: '$name $extra',
        );
      }
    }
    for (final method in [HttpMethod.get, HttpMethod.put, HttpMethod.delete]) {
      expect(
        allowList.permits(_send(method, 'command', body: {'name': 'RssSync'})),
        isFalse,
        reason: method.name,
      );
    }
  });

  test('permits the system reads only', () {
    ServiceRequest log(Map<String, List<String>> query) =>
        _send(HttpMethod.get, 'log', query: query);
    Map<String, List<String>> page({String? level}) => {
      'page': ['1'],
      'pageSize': ['50'],
      'sortKey': ['time'],
      'sortDirection': ['descending'],
      if (level != null) 'level': [level],
    };
    final listed = [
      for (final path in [
        'system/status',
        'health',
        'diskspace',
        'rootfolder',
        'command',
        'system/task',
        'update',
      ])
        _send(HttpMethod.get, path),
      log(page()),
      for (final level in ['info', 'warn', 'error']) log(page(level: level)),
    ];
    for (final request in listed) {
      expect(
        allowList.permits(request),
        isTrue,
        reason: '${request.path} ${request.query}',
      );
    }
    final refused = [
      for (final path in ['system/task', 'update', 'command', 'health'])
        _send(
          HttpMethod.get,
          path,
          query: {
            'x': ['1'],
          },
        ),
      log(page(level: 'trace')),
      log({
        ...page(),
        'sortKey': ['message'],
      }),
      log({
        ...page(),
        'x': ['1'],
      }),
      _send(HttpMethod.get, 'log/file'),
      _send(HttpMethod.get, 'log/file/update'),
      _send(HttpMethod.get, 'log/file/radarr.txt'),
      _send(HttpMethod.get, 'system/logs/files'),
      _send(HttpMethod.get, 'update/changelog'),
      _send(HttpMethod.get, 'system/backup'),
      _send(HttpMethod.post, 'system/task'),
      _send(HttpMethod.put, 'update'),
      _send(HttpMethod.post, 'log'),
      _send(HttpMethod.delete, 'log'),
      _send(HttpMethod.post, 'system/backup'),
      _send(HttpMethod.post, 'system/restart'),
      _send(HttpMethod.post, 'system/shutdown'),
      _send(HttpMethod.post, 'command', body: {'name': 'ApplicationUpdate'}),
      _send(HttpMethod.post, 'command', body: {'name': 'Backup'}),
      _send(HttpMethod.post, 'command', body: {'name': 'DeleteLogFiles'}),
    ];
    for (final request in refused) {
      expect(
        allowList.permits(request),
        isFalse,
        reason: '${request.method.name} ${request.path} ${request.query}',
      );
    }
  });

  test('permits the import lists read and nothing that changes a list', () {
    expect(allowList.permits(_send(HttpMethod.get, 'importlist')), isTrue);
    expect(
      allowList.permits(_send(HttpMethod.get, 'importlist/movie')),
      isTrue,
    );
    expect(
      allowList.permits(
        _send(
          HttpMethod.get,
          'importlist/movie',
          query: {
            'x': ['1'],
          },
        ),
      ),
      isFalse,
    );
    final refused = [
      _send(
        HttpMethod.get,
        'importlist',
        query: {
          'x': ['1'],
        },
      ),
      _send(HttpMethod.get, 'importlist/1'),
      _send(HttpMethod.get, 'importlist/schema'),
      _send(HttpMethod.get, 'exclusions'),
      _send(HttpMethod.get, 'importlistexclusion'),
      _send(HttpMethod.post, 'importlist', body: {'name': 'x'}),
      _send(HttpMethod.post, 'importlist/test', body: {'name': 'x'}),
      _send(HttpMethod.post, 'importlist/testall'),
      _send(HttpMethod.post, 'importlist/movie', body: {'tmdbId': 1}),
      _send(HttpMethod.put, 'importlist/1', body: {'id': 1}),
      _send(
        HttpMethod.put,
        'importlist/bulk',
        body: {
          'ids': [1],
        },
      ),
      _send(HttpMethod.delete, 'importlist/1'),
      _send(
        HttpMethod.delete,
        'importlist/bulk',
        body: {
          'ids': [1],
        },
      ),
      _send(HttpMethod.post, 'exclusions', body: {'tmdbId': 1}),
      _send(HttpMethod.delete, 'exclusions/1'),
      _send(HttpMethod.post, 'command', body: {'name': 'ImportListSync'}),
    ];
    for (final request in refused) {
      expect(
        allowList.permits(request),
        isFalse,
        reason: '${request.method.name} ${request.path} ${request.query}',
      );
    }
  });

  test('permits the rename preview and RenameFiles with a movie and its '
      'files only', () {
    final listed = [
      _send(
        HttpMethod.get,
        'rename',
        query: {
          'movieId': ['1'],
        },
      ),
      _send(
        HttpMethod.post,
        'command',
        body: {
          'name': 'RenameFiles',
          'movieId': 1,
          'files': [1, 2],
        },
      ),
    ];
    for (final request in listed) {
      expect(allowList.permits(request), isTrue, reason: '${request.body}');
    }
    final unlisted = [
      _send(HttpMethod.get, 'rename'),
      _send(
        HttpMethod.get,
        'rename',
        query: {
          'movieId': [''],
        },
      ),
      _send(
        HttpMethod.get,
        'rename',
        query: {
          'movieId': ['1'],
          'path': ['/elsewhere'],
        },
      ),
      _send(HttpMethod.post, 'rename', body: {'movieId': 1}),
      _send(HttpMethod.put, 'rename', body: {'movieId': 1}),
      _send(HttpMethod.delete, 'rename'),
      for (final body in <Map<String, Object?>>[
        {'name': 'RenameFiles'},
        {'name': 'RenameFiles', 'movieId': 1},
        {
          'name': 'RenameFiles',
          'files': [1],
        },
        {'name': 'RenameFiles', 'movieId': 1, 'files': <int>[]},
        {
          'name': 'RenameFiles',
          'movieId': null,
          'files': [1],
        },
        {
          'name': 'RenameFiles',
          'seriesId': 1,
          'files': [1],
        },
        {
          'name': 'RenameFiles',
          'movieId': 1,
          'files': [1],
          'path': '/x',
        },
        {
          'name': 'RenameFiles',
          'movieId': 1,
          'files': [1],
          'newPath': 'x',
        },
        {
          'name': 'RenameFiles',
          'movieId': 1,
          'files': [1],
          'extra': true,
        },
        {
          'name': 'RenameMovie',
          'movieId': 1,
          'files': [1],
        },
        {
          'name': 'MoveFiles',
          'movieId': 1,
          'files': [1],
        },
        {
          'name': 'MoveMovie',
          'movieIds': [1],
        },
        {
          'name': 'RenameFolders',
          'movieIds': [1],
        },
      ])
        _send(HttpMethod.post, 'command', body: body),
      _send(
        HttpMethod.post,
        'command',
        query: {
          'path': ['/x'],
        },
        body: {
          'name': 'RenameFiles',
          'movieId': 1,
          'files': [1],
        },
      ),
    ];
    for (final request in unlisted) {
      expect(
        allowList.permits(request),
        isFalse,
        reason: '${request.method.name} ${request.path} ${request.body}',
      );
    }
  });

  test('permits the bulk delete and RenameMovie with their fields only', () {
    Map<String, Object?> deletion() => {
      'movieIds': [1, 2],
      'deleteFiles': false,
      'addImportExclusion': true,
    };
    final listed = [
      _send(HttpMethod.delete, 'movie/editor', body: deletion()),
      _send(
        HttpMethod.delete,
        'movie/editor',
        body: deletion()..['deleteFiles'] = true,
      ),
      _send(
        HttpMethod.post,
        'command',
        body: {
          'name': 'RenameMovie',
          'movieIds': [1, 2],
        },
      ),
    ];
    for (final request in listed) {
      expect(allowList.permits(request), isTrue, reason: '${request.body}');
    }
    final unlisted = [
      for (final field in deletion().keys)
        _send(
          HttpMethod.delete,
          'movie/editor',
          body: deletion()..remove(field),
        ),
      for (final extra in ['path', 'rootFolderPath', 'tags', 'monitored'])
        _send(
          HttpMethod.delete,
          'movie/editor',
          body: deletion()..[extra] = 'x',
        ),
      _send(
        HttpMethod.delete,
        'movie/editor',
        body: deletion()..['deleteFiles'] = 'yes',
      ),
      _send(
        HttpMethod.delete,
        'movie/editor',
        body: deletion()..['movieIds'] = <int>[],
      ),
      _send(
        HttpMethod.delete,
        'movie/editor',
        query: {
          'deleteFiles': ['true'],
        },
        body: deletion(),
      ),
      _send(HttpMethod.delete, 'movie/editor'),
      for (final body in <Map<String, Object?>>[
        {'name': 'RenameMovie'},
        {'name': 'RenameMovie', 'movieIds': <int>[]},
        {
          'name': 'RenameMovie',
          'movieIds': [1],
          'path': '/x',
        },
        {
          'name': 'RenameMovie',
          'movieIds': [1],
          'files': [1],
        },
        {'name': 'RenameMovie', 'movieId': 1},
      ])
        _send(HttpMethod.post, 'command', body: body),
    ];
    for (final request in unlisted) {
      expect(
        allowList.permits(request),
        isFalse,
        reason: '${request.method.name} ${request.path} ${request.body}',
      );
    }
  });

  test(
    'permits the collection reads, one monitor write and RefreshCollections',
    () {
      final listed = [
        _send(HttpMethod.get, 'collection'),
        _send(
          HttpMethod.get,
          'extrafile',
          query: {
            'movieId': ['1'],
          },
        ),
        for (final monitored in [true, false])
          _send(
            HttpMethod.put,
            'collection',
            body: {
              'collectionIds': [1],
              'monitored': monitored,
            },
          ),
        _send(
          HttpMethod.post,
          'command',
          body: {
            'name': 'RefreshCollections',
            'collectionIds': [1],
          },
        ),
      ];
      for (final request in listed) {
        expect(
          allowList.permits(request),
          isTrue,
          reason: '${request.method.name} ${request.path} ${request.body}',
        );
      }
    },
  );

  test(
    'refuses every other write to a collection, and an extra file write',
    () {
      final unlisted = [
        _send(HttpMethod.get, 'extrafile'),
        _send(
          HttpMethod.get,
          'collection',
          query: {
            'x': ['1'],
          },
        ),
        _send(HttpMethod.put, 'collection/1', body: {'monitored': true}),
        _send(HttpMethod.post, 'collection', body: {'title': 'x'}),
        _send(HttpMethod.delete, 'collection/1'),
        _send(HttpMethod.put, 'extrafile/1', body: <String, Object?>{}),
        _send(HttpMethod.delete, 'extrafile/1'),
        for (final body in <Map<String, Object?>>[
          {'collectionIds': <int>[], 'monitored': true},
          {
            'collectionIds': [1],
          },
          {'monitored': true},
          {
            'collectionIds': [1],
            'monitored': true,
            'rootFolderPath': '/data',
          },
          {
            'collectionIds': [1],
            'monitored': true,
            'qualityProfileId': 1,
          },
          {
            'collectionIds': [1],
            'monitored': 'yes',
          },
        ])
          _send(HttpMethod.put, 'collection', body: body),
        for (final body in <Map<String, Object?>>[
          {'name': 'RefreshCollections'},
          {'name': 'RefreshCollections', 'collectionIds': <int>[]},
          {
            'name': 'RefreshCollections',
            'collectionIds': [1],
            'path': '/x',
          },
        ])
          _send(HttpMethod.post, 'command', body: body),
      ];
      for (final request in unlisted) {
        expect(
          allowList.permits(request),
          isFalse,
          reason: '${request.method.name} ${request.path} ${request.body}',
        );
      }
    },
  );

  test('permits changing a movie file by its id with quality, languages and '
      'release group only, never a path', () {
    final quality = {
      'quality': {'id': 19, 'name': 'Bluray-2160p'},
    };
    final listed = [
      for (final body in <Map<String, Object?>>[
        {
          'movieFileIds': [1],
        },
        {
          'movieFileIds': [1],
          'quality': quality,
          'languages': [
            {'id': 4, 'name': 'German'},
          ],
          'releaseGroup': 'GRP',
        },
        {
          'movieFileIds': [1],
          'releaseGroup': 'GRP',
        },
      ])
        _send(HttpMethod.put, 'moviefile/editor', body: body),
    ];
    for (final request in listed) {
      expect(allowList.permits(request), isTrue, reason: '${request.body}');
    }
    final unlisted = [
      _send(HttpMethod.put, 'moviefile/editor', body: <String, Object?>{}),
      _send(HttpMethod.put, 'moviefile/editor'),
      _send(
        HttpMethod.post,
        'moviefile/editor',
        body: {
          'movieFileIds': [1],
        },
      ),
      _send(
        HttpMethod.put,
        'moviefile/bulk',
        body: {
          'movieFileIds': [1],
        },
      ),
      _send(
        HttpMethod.put,
        'moviefile/1',
        body: {
          'movieFileIds': [1],
        },
      ),
      _send(
        HttpMethod.put,
        'moviefile/editor',
        query: {
          'path': ['/x'],
        },
        body: {
          'movieFileIds': [1],
        },
      ),
      for (final field in [
        'path',
        'relativePath',
        'sceneName',
        'edition',
        'indexerFlags',
        'movieId',
      ])
        _send(
          HttpMethod.put,
          'moviefile/editor',
          body: {
            'movieFileIds': [1],
            field: 'x',
          },
        ),
    ];
    for (final request in unlisted) {
      expect(
        allowList.permits(request),
        isFalse,
        reason: '${request.method.name} ${request.path} ${request.body}',
      );
    }
  });

  test('lists no write outside the library and its activity', () {
    for (final entry in allowList.entries) {
      if (entry.method == HttpMethod.get) continue;
      expect(entry.path, startsWith('api/v3/'));
      expect(_writable, contains(entry.path.split('/')[2]), reason: entry.path);
    }
  });
}
