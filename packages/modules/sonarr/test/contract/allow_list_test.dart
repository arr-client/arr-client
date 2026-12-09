import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';

const _writable = {
  'blocklist',
  'command',
  'episode',
  'episodefile',
  'history',
  'manualimport',
  'queue',
  'release',
  'seasonpass',
  'series',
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
          'includeUnknownSeriesItems': ['true'],
        },
      ),
      _send(
        HttpMethod.post,
        'command',
        body: {
          'name': 'EpisodeSearch',
          'episodeIds': [1],
        },
      ),
      _send(HttpMethod.post, 'command', body: {'name': 'RefreshSeries'}),
      _send(HttpMethod.post, 'command', body: {'name': 'RssSync'}),
      _send(
        HttpMethod.post,
        'command',
        body: {'name': 'MissingEpisodeSearch', 'monitored': true},
      ),
      _send(
        HttpMethod.delete,
        'episodefile/bulk',
        body: {
          'episodeFileIds': [1, 2],
        },
      ),
      _send(
        HttpMethod.put,
        'episodefile/bulk',
        body: [
          {
            'id': 1,
            'quality': {
              'quality': {'id': 4, 'name': 'HDTV-720p'},
              'revision': {'version': 1},
            },
            'languages': [
              {'id': 1, 'name': 'English'},
            ],
            'releaseGroup': 'GROUP',
          },
          {'id': 2, 'releaseGroup': 'GROUP'},
        ],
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
        'CutoffUnmetEpisodeSearch',
        'DeleteLogFiles',
        'Restart',
        'Shutdown',
      ])
        _send(HttpMethod.post, 'command', body: {'name': name}),
      for (final body in <Map<String, Object?>>[
        {'name': 'RssSync', 'seriesIds': <int>[]},
        {'name': 'RssSync', 'trigger': 'manual'},
        {'name': 'RefreshSeries', 'isNewSeries': true},
        {'name': 'RefreshSeries', 'seriesIds': <int>[]},
        {'name': 'rssSync'},
        {'name': 'MissingEpisodeSearch'},
        {'name': 'MissingEpisodeSearch', 'monitored': false},
        {'name': 'MissingEpisodeSearch', 'monitored': 'false'},
        {'name': 'MissingEpisodeSearch', 'monitored': true, 'seriesId': 1},
        {
          'name': 'MissingEpisodeSearch',
          'monitored': true,
          'seriesIds': [1],
        },
        {'name': 'MissingEpisodeSearch', 'monitored': true, 'Monitored': false},
      ])
        _send(HttpMethod.post, 'command', body: body),
      for (final body in <Map<String, Object?>>[
        {'name': 'EpisodeSearch', 'episodeIds': <int>[]},
        {'name': 'SeasonSearch', 'seriesId': null, 'seasonNumber': 1},
        {'name': 'SeriesSearch', 'seriesId': null},
        {'name': 'RefreshSeries', 'seriesIds': <int>[]},
        {'name': 'RefreshSeries', 'seriesIds': null},
        {'name': 'RefreshSeries', 'seriesId': 1},
        {'name': 'RefreshSeries', 'seriesId': 1, 'seriesIds': <int>[]},
        {'name': 'RescanSeries', 'seriesId': null},
        {'name': 'ManualImport', 'files': <Object>[]},
      ])
        _send(HttpMethod.post, 'command', body: body),
      _send(
        HttpMethod.get,
        'release',
        query: {
          'episodeId': [''],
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
      _send(HttpMethod.get, 'queue'),
      _send(HttpMethod.delete, 'series/1'),
      for (final flag in ['deleteFiles', 'addImportListExclusion'])
        _send(
          HttpMethod.delete,
          'series/1',
          query: {
            flag: ['false'],
          },
        ),
      _send(
        HttpMethod.delete,
        'series/1',
        query: {
          'deleteFiles': ['true'],
          'addImportExclusion': ['true'],
        },
      ),
      _send(
        HttpMethod.delete,
        'series/editor',
        body: {
          'seriesIds': [1],
        },
      ),
      for (final body in <Object?>[
        <String, Object?>{},
        {'episodeFileIds': <int>[]},
        {
          'episodeFileIds': [1],
          'deleteFromDisk': false,
        },
      ])
        _send(HttpMethod.delete, 'episodefile/bulk', body: body),
      _send(HttpMethod.delete, 'episodefile/bulk'),
      for (final body in <Object?>[
        <Object?>[],
        {'id': 1, 'releaseGroup': 'A'},
        [
          {'releaseGroup': 'A'},
        ],
        [
          {'id': 1, 'path': '/elsewhere/file.mkv'},
        ],
        [
          {'id': 1, 'relativePath': 'other/file.mkv'},
        ],
        [
          {'id': 1, 'sceneName': 'Scene.Name'},
        ],
        [
          {'id': 1},
          {'id': 2, 'seriesId': 9},
        ],
      ])
        _send(HttpMethod.put, 'episodefile/bulk', body: body),
      _send(HttpMethod.put, 'episodefile/1', body: <String, Object?>{}),
      _send(HttpMethod.put, 'episodefile/editor', body: <String, Object?>{}),
      for (final move in ['true', 'false'])
        _send(
          HttpMethod.put,
          'series/1',
          query: {
            'moveFiles': [move],
          },
          body: <String, Object?>{},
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

  test('permits the bulk editor with its closed body and nothing more', () {
    ServiceRequest editor(Object? body, {Map<String, List<String>>? query}) =>
        _send(HttpMethod.put, 'series/editor', body: body, query: query ?? {});
    final listed = [
      editor({
        'seriesIds': [1, 2],
        'monitored': false,
      }),
      editor({
        'seriesIds': [1],
        'monitorNewItems': 'none',
        'seriesType': 'anime',
        'seasonFolder': true,
        'qualityProfileId': 4,
        'tags': [2],
        'applyTags': 'add',
      }),
      editor({
        'seriesIds': [1],
        'tags': <int>[],
        'applyTags': 'replace',
      }),
    ];
    for (final request in listed) {
      expect(allowList.permits(request), isTrue, reason: '${request.body}');
    }
    final refused = [
      for (final extra in <Map<String, Object?>>[
        {'rootFolderPath': '/data/elsewhere'},
        {'rootFolderPath': ''},
        {'moveFiles': true},
        {'moveFiles': false},
        {'deleteFiles': true},
        {'addImportListExclusion': true},
        {'path': '/data/other'},
        {'RootFolderPath': '/data/elsewhere'},
        {'MoveFiles': true},
      ])
        editor({
          'seriesIds': [1],
          'monitored': true,
          ...extra,
        }),
      editor(<String, Object?>{}),
      editor({'monitored': true}),
      editor({'seriesIds': <int>[], 'monitored': true}),
      editor({
        'seriesIds': [1],
        'seriesType': 'nonsense',
      }),
      editor({
        'seriesIds': [1],
        'monitorNewItems': 'future',
      }),
      editor({
        'seriesIds': [1],
        'tags': [2],
        'applyTags': 'nonsense',
      }),
      editor(
        {
          'seriesIds': [1],
          'monitored': true,
        },
        query: {
          'moveFiles': ['true'],
        },
      ),
      _send(HttpMethod.put, 'series/editor'),
      _send(
        HttpMethod.post,
        'series/editor',
        body: {
          'seriesIds': [1],
        },
      ),
      _send(
        HttpMethod.delete,
        'series/editor',
        body: {
          'seriesIds': [1],
          'deleteFiles': true,
        },
      ),
    ];
    for (final request in refused) {
      expect(
        allowList.permits(request),
        isFalse,
        reason: '${request.method.name} ${request.body}',
      );
    }
  });

  test('permits the bulk delete and the season pass with closed bodies', () {
    ServiceRequest delete(Object? body, {Map<String, List<String>>? query}) =>
        _send(
          HttpMethod.delete,
          'series/editor',
          body: body,
          query: query ?? {},
        );
    ServiceRequest pass(Object? body) =>
        _send(HttpMethod.post, 'seasonpass', body: body);
    final listed = [
      for (final files in [true, false])
        for (final exclusion in [true, false])
          delete({
            'seriesIds': [1, 2],
            'deleteFiles': files,
            'addImportListExclusion': exclusion,
          }),
      pass({
        'series': [
          {'id': 1},
          {'id': 2},
        ],
        'monitoringOptions': {'monitor': 'future'},
      }),
    ];
    for (final request in listed) {
      expect(allowList.permits(request), isTrue, reason: '${request.body}');
    }
    final refused = [
      delete({
        'seriesIds': <int>[],
        'deleteFiles': false,
        'addImportListExclusion': false,
      }),
      delete({'deleteFiles': false, 'addImportListExclusion': false}),
      delete({
        'seriesIds': [1],
        'addImportListExclusion': false,
      }),
      delete({
        'seriesIds': [1],
        'deleteFiles': false,
      }),
      delete({
        'seriesIds': [1],
        'deleteFiles': 'yes',
        'addImportListExclusion': false,
      }),
      for (final extra in <Map<String, Object?>>[
        {'rootFolderPath': '/data/elsewhere'},
        {'moveFiles': true},
        {'path': '/data/other'},
        {'monitored': false},
        {'DeleteFiles': true},
      ])
        delete({
          'seriesIds': [1],
          'deleteFiles': false,
          'addImportListExclusion': false,
          ...extra,
        }),
      delete(
        {
          'seriesIds': [1],
          'deleteFiles': false,
          'addImportListExclusion': false,
        },
        query: {
          'deleteFiles': ['true'],
        },
      ),
      _send(HttpMethod.delete, 'series/editor'),
      pass({
        'series': [
          {'id': 1},
        ],
      }),
      pass({
        'series': <Object>[],
        'monitoringOptions': {'monitor': 'all'},
      }),
      pass({
        'series': [
          {'id': 1},
        ],
        'monitoringOptions': {'monitor': 'all'},
        'rootFolderPath': '/data/elsewhere',
      }),
    ];
    for (final request in refused) {
      expect(
        allowList.permits(request),
        isFalse,
        reason: '${request.method.name} ${request.body}',
      );
    }
  });

  test(
    'permits the five reads of the status screen and nothing around them',
    () {
      for (final path in [
        'system/status',
        'health',
        'diskspace',
        'rootfolder',
        'command',
      ]) {
        expect(
          allowList.permits(_send(HttpMethod.get, path)),
          isTrue,
          reason: path,
        );
        expect(
          allowList.permits(
            _send(
              HttpMethod.get,
              path,
              query: {
                'x': ['1'],
              },
            ),
          ),
          isFalse,
          reason: '$path with a parameter',
        );
      }
      for (final request in [
        _send(HttpMethod.post, 'health'),
        _send(HttpMethod.post, 'system/restart'),
        _send(HttpMethod.post, 'system/shutdown'),
        _send(HttpMethod.get, 'system/backup'),
        _send(HttpMethod.delete, 'command/1'),
        _send(HttpMethod.post, 'command', body: {'name': 'CheckHealth'}),
        _send(HttpMethod.post, 'command', body: {'name': 'Restart'}),
      ]) {
        expect(
          allowList.permits(request),
          isFalse,
          reason: '${request.method.name} ${request.path}',
        );
      }
    },
  );

  test('permits the scheduled tasks, updates and events reads only', () {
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
      _send(HttpMethod.get, 'system/task'),
      _send(HttpMethod.get, 'update'),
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
      _send(
        HttpMethod.get,
        'system/task',
        query: {
          'x': ['1'],
        },
      ),
      _send(
        HttpMethod.get,
        'update',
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
      _send(HttpMethod.get, 'log/file/sonarr.txt'),
      _send(HttpMethod.get, 'system/logs/files'),
      _send(HttpMethod.get, 'update/changelog'),
      _send(HttpMethod.post, 'system/task'),
      _send(HttpMethod.put, 'update'),
      _send(HttpMethod.post, 'log'),
      _send(HttpMethod.delete, 'log'),
      _send(HttpMethod.post, 'system/backup'),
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
      _send(HttpMethod.get, 'importlistexclusion'),
      _send(HttpMethod.post, 'importlist', body: {'name': 'x'}),
      _send(HttpMethod.post, 'importlist/test', body: {'name': 'x'}),
      _send(HttpMethod.post, 'importlist/testall'),
      _send(HttpMethod.post, 'importlist/action/getPlexTvUrl'),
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
      _send(HttpMethod.post, 'importlistexclusion', body: {'tvdbId': 1}),
      _send(HttpMethod.delete, 'importlistexclusion/1'),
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

  test('permits the history and blocklist filters, and only those', () {
    ServiceRequest history(Map<String, List<String>> query) =>
        _send(HttpMethod.get, 'history', query: query);
    ServiceRequest blocklist(Map<String, List<String>> query) =>
        _send(HttpMethod.get, 'blocklist', query: query);
    final listed = [
      for (final kind in ['1', '3', '4', '5', '6', '7'])
        history({
          'eventType': [kind],
          'page': ['1'],
        }),
      history({
        'seriesIds': ['1', '2'],
        'quality': ['3', '7'],
        'languages': ['1', '4'],
        'includeSeries': ['true'],
        'includeEpisode': ['true'],
      }),
      for (final protocol in ['torrent', 'usenet'])
        blocklist({
          'protocols': [protocol],
          'seriesIds': ['1', '2'],
        }),
    ];
    for (final request in listed) {
      expect(allowList.permits(request), isTrue, reason: '${request.query}');
    }
    final unlisted = [
      history({
        'eventType': ['2'],
      }),
      history({
        'eventType': ['1', '3'],
      }),
      history({
        'eventType': ['grabbed'],
      }),
      history({
        'sortBy': ['date'],
      }),
      blocklist({
        'protocols': ['unknown'],
      }),
      blocklist({
        'protocols': ['torrent', 'usenet'],
      }),
      blocklist({
        'quality': ['3'],
      }),
    ];
    for (final request in unlisted) {
      expect(allowList.permits(request), isFalse, reason: '${request.query}');
    }
  });

  test('lists no write outside the library and its activity', () {
    for (final entry in allowList.entries) {
      if (entry.method == HttpMethod.get) continue;
      expect(entry.path, startsWith('api/v3/'));
      expect(_writable, contains(entry.path.split('/')[2]), reason: entry.path);
    }
  });

  test('permits adding a series, with a path only as a field of the body', () {
    final body = {
      'tvdbId': 1,
      'rootFolderPath': '/tv',
      'qualityProfileId': 1,
      'addOptions': {'monitor': 'all'},
    };
    expect(
      allowList.permits(_send(HttpMethod.post, 'series', body: body)),
      isTrue,
    );
    expect(
      allowList.permits(
        _send(HttpMethod.post, 'series', body: {...body, 'path': '/tv/Folder'}),
      ),
      isTrue,
    );
    for (final missing in body.keys) {
      expect(
        allowList.permits(
          _send(HttpMethod.post, 'series', body: {...body}..remove(missing)),
        ),
        isFalse,
        reason: 'without $missing',
      );
    }
    expect(
      allowList.permits(
        _send(
          HttpMethod.post,
          'series',
          query: {
            'path': ['/tv/Folder'],
          },
          body: body,
        ),
      ),
      isFalse,
    );
    expect(
      allowList.permits(_send(HttpMethod.post, 'series/import', body: [body])),
      isFalse,
    );
  });

  test(
    'permits the rename preview and the two rename commands, and only those',
    () {
      final listed = [
        _send(
          HttpMethod.get,
          'rename',
          query: {
            'seriesId': ['1'],
          },
        ),
        _send(
          HttpMethod.get,
          'rename',
          query: {
            'seriesId': ['1'],
            'seasonNumber': ['0'],
          },
        ),
        _send(
          HttpMethod.post,
          'command',
          body: {
            'name': 'RenameFiles',
            'seriesId': 1,
            'files': [1, 2],
          },
        ),
        _send(
          HttpMethod.post,
          'command',
          body: {
            'name': 'RenameSeries',
            'seriesIds': [1],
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
            'seriesId': [''],
          },
        ),
        _send(
          HttpMethod.get,
          'rename',
          query: {
            'seriesId': ['1'],
            'path': ['/elsewhere'],
          },
        ),
        _send(HttpMethod.post, 'rename', body: {'seriesId': 1}),
        _send(HttpMethod.put, 'rename', body: {'seriesId': 1}),
        _send(HttpMethod.delete, 'rename'),
        for (final body in <Map<String, Object?>>[
          {'name': 'RenameFiles'},
          {'name': 'RenameFiles', 'seriesId': 1},
          {
            'name': 'RenameFiles',
            'files': [1],
          },
          {'name': 'RenameFiles', 'seriesId': 1, 'files': <int>[]},
          {
            'name': 'RenameFiles',
            'seriesId': null,
            'files': [1],
          },
          {
            'name': 'RenameFiles',
            'seriesId': 1,
            'files': [1],
            'path': '/x',
          },
          {
            'name': 'RenameFiles',
            'seriesId': 1,
            'files': [1],
            'newPath': 'x',
          },
          {
            'name': 'RenameFiles',
            'seriesId': 1,
            'files': [1],
            'extra': true,
          },
          {'name': 'RenameSeries'},
          {'name': 'RenameSeries', 'seriesIds': <int>[]},
          {
            'name': 'RenameSeries',
            'seriesIds': [1],
            'path': '/x',
          },
          {
            'name': 'RenameSeries',
            'seriesIds': [1],
            'seriesId': 1,
          },
          {'name': 'RenameSeries', 'seriesId': 1},
          {
            'name': 'RenameEpisodes',
            'seriesId': 1,
            'files': [1],
          },
          {
            'name': 'MoveFiles',
            'seriesId': 1,
            'files': [1],
          },
          {
            'name': 'MoveSeries',
            'seriesIds': [1],
          },
          {
            'name': 'RenameFolders',
            'seriesIds': [1],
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
            'seriesId': 1,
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
    },
  );
}
