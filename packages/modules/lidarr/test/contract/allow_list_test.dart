import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';

const _writable = {
  'album',
  'albumstudio',
  'artist',
  'blocklist',
  'command',
  'history',
  'manualimport',
  'queue',
  'release',
  'trackfile',
};

const _newArtist = <String, Object?>{
  'foreignArtistId': 'a',
  'rootFolderPath': '/music',
  'qualityProfileId': 1,
  'addOptions': {'monitor': 'none'},
};

const _newAlbum = <String, Object?>{
  'foreignAlbumId': 'b',
  'title': 't',
  'artist': _newArtist,
  'monitored': true,
  'addOptions': {'searchForNewAlbum': false},
};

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
  test('permits reading the metadata settings and never writing them', () {
    ServiceRequest settings(
      HttpMethod method, [
      String path = 'config/metadataprovider',
    ]) => ServiceRequest(method, 'api/v1/$path');

    expect(allowList.permits(settings(HttpMethod.get)), isTrue);
    for (final request in [
      settings(HttpMethod.put),
      settings(HttpMethod.post),
      settings(HttpMethod.delete),
      settings(HttpMethod.put, 'config/metadataprovider/1'),
    ]) {
      expect(allowList.permits(request), isFalse, reason: request.path);
    }
  });

  test('permits reading the naming settings and nothing else of them', () {
    ServiceRequest naming(
      HttpMethod method, {
      String path = 'config/naming',
      Map<String, List<String>> query = const {},
    }) => ServiceRequest(method, 'api/v1/$path', query: query);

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
          'includeUnknownArtistItems': ['true'],
        },
      ),
      _send(
        HttpMethod.post,
        'command',
        body: {
          'name': 'AlbumSearch',
          'albumIds': [1],
        },
      ),
      _send(
        HttpMethod.post,
        'command',
        body: {
          'name': 'RescanFolders',
          'folders': ['/music/a'],
          'artistIds': [1],
          'addNewArtists': false,
        },
      ),
      for (final body in <Map<String, Object?>>[
        {'name': 'RefreshArtist'},
        {'name': 'RssSync'},
        {'name': 'MissingAlbumSearch', 'monitored': true},
        {
          'name': 'RenameArtist',
          'artistIds': [1, 2],
        },
        {
          'name': 'RenameFiles',
          'artistId': 1,
          'files': [4, 2],
        },
        {
          'name': 'RetagFiles',
          'artistId': 1,
          'files': [4, 2],
        },
      ])
        _send(HttpMethod.post, 'command', body: body),
      for (final path in ['rename', 'retag']) ...[
        _send(
          HttpMethod.get,
          path,
          query: {
            'artistId': ['1'],
          },
        ),
        _send(
          HttpMethod.get,
          path,
          query: {
            'artistId': ['1'],
            'albumId': ['13'],
          },
        ),
      ],
      _send(HttpMethod.get, 'command'),
      _send(
        HttpMethod.delete,
        'artist/editor',
        body: {
          'artistIds': [1, 2],
          'deleteFiles': false,
          'addImportListExclusion': true,
        },
      ),
      for (final choice in ['all', 'none', 'new']) ...[
        _send(
          HttpMethod.post,
          'artist',
          body: {..._newArtist, 'monitorNewItems': choice},
        ),
        _send(HttpMethod.put, 'artist/1', body: {'monitorNewItems': choice}),
      ],
      _send(HttpMethod.post, 'artist', body: {..._newArtist, 'path': '/a/b'}),
      _send(HttpMethod.post, 'album', body: _newAlbum),
      _send(
        HttpMethod.get,
        'artist',
        query: {
          'mbId': ['a'],
        },
      ),
      _send(
        HttpMethod.get,
        'album',
        query: {
          'foreignAlbumId': ['b'],
        },
      ),
      _send(HttpMethod.get, 'importlist'),
      _send(
        HttpMethod.get,
        'filesystem',
        query: {
          'path': ['/music/'],
          'includeFiles': ['false'],
        },
      ),
      for (final kind in ['artist', 'album'])
        _send(
          HttpMethod.get,
          'mediacover/$kind/1/cover.jpg',
          query: {
            'lastWrite': ['1'],
          },
        ),
    ];
    for (final request in listed) {
      expect(allowList.permits(request), isTrue, reason: request.path);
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

  test('refuses what is not listed', () {
    final unlisted = [
      for (final path in [
        'config/host',
        'customformat',
        'downloadclient',
        'indexer',
        'metadataprofile',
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
      for (final name in ['ApplicationUpdate', 'Backup', 'RenameFolders'])
        _send(HttpMethod.post, 'command', body: {'name': name}),
      for (final body in <Map<String, Object?>>[
        {'name': 'RefreshArtist', 'artistIds': <int>[]},
        {'name': 'RefreshArtist', 'monitored': true},
        {
          'name': 'RssSync',
          'artistIds': [1],
        },
        {'name': 'MissingAlbumSearch'},
        {'name': 'MissingAlbumSearch', 'monitored': false},
        {'name': 'MissingAlbumSearch', 'monitored': true, 'artistId': 1},
        {'name': 'RenameArtist'},
        {
          'name': 'RenameArtist',
          'artistIds': [1],
          'files': <int>[],
        },
        for (final name in ['RenameFiles', 'RetagFiles']) ...[
          {'name': name},
          {'name': name, 'artistId': 1},
          {
            'name': name,
            'files': [1],
          },
          {'name': name, 'artistId': 1, 'files': <int>[]},
          {
            'name': name,
            'artistId': 1,
            'files': [1],
            'path': '/music',
          },
          {
            'name': name,
            'artistIds': [1],
            'files': [1],
          },
          {
            'name': name,
            'artistId': 1,
            'files': [1],
            'albumId': 1,
          },
        ],
        {'name': 'RefreshAlbum'},
        {'name': 'RefreshAlbum', 'albumId': null},
        {'name': 'AlbumSearch', 'albumIds': <int>[]},
        {'name': 'AlbumSearch'},
        {
          'name': 'AlbumSearch',
          'albumIds': [1],
          'artistId': 1,
        },
        {'name': 'ArtistSearch', 'artistId': null},
        {'name': 'RescanFolders', 'addNewArtists': false},
        {
          'name': 'RescanFolders',
          'artistIds': [1],
          'addNewArtists': false,
        },
        {
          'name': 'RescanFolders',
          'folders': ['/music/a'],
          'artistIds': [1],
        },
      ])
        _send(HttpMethod.post, 'command', body: body),
      _send(HttpMethod.get, 'release'),
      _send(
        HttpMethod.get,
        'artist',
        query: {
          'mbId': [''],
        },
      ),
      _send(
        HttpMethod.get,
        'album',
        query: {
          'foreignAlbumId': [''],
        },
      ),
      _send(HttpMethod.post, 'album', body: {..._newAlbum, 'bogus': 1}),
      _send(HttpMethod.post, 'album', body: {..._newAlbum, 'path': '/a'}),
      _send(HttpMethod.post, 'album', body: {..._newAlbum, 'id': 4}),
      _send(HttpMethod.post, 'album', body: {..._newAlbum}..remove('artist')),
      _send(
        HttpMethod.post,
        'album',
        body: {..._newAlbum}..remove('addOptions'),
      ),
      _send(
        HttpMethod.post,
        'album',
        body: {..._newAlbum, 'addOptions': <String, Object?>{}},
      ),
      for (final path in ['rename', 'retag']) ...[
        _send(HttpMethod.get, path),
        _send(
          HttpMethod.get,
          path,
          query: {
            'albumId': ['13'],
          },
        ),
        _send(
          HttpMethod.get,
          path,
          query: {
            'artistId': ['1'],
            'path': ['/music'],
          },
        ),
        _send(HttpMethod.post, path, body: {'artistId': 1}),
        _send(HttpMethod.put, path, body: {'artistId': 1}),
        _send(HttpMethod.delete, path),
      ],
      _send(HttpMethod.get, 'queue'),
      _send(HttpMethod.delete, 'artist/1'),
      _send(HttpMethod.post, 'artist', body: <String, Object?>{}),
      _send(HttpMethod.post, 'artist', body: {..._newArtist, 'bogus': 1}),
      _send(
        HttpMethod.post,
        'artist',
        body: {..._newArtist, 'moveFiles': true},
      ),
      _send(
        HttpMethod.post,
        'artist',
        body: {..._newArtist}..remove('foreignArtistId'),
      ),
      _send(
        HttpMethod.post,
        'artist',
        body: {..._newArtist}..remove('qualityProfileId'),
      ),
      _send(
        HttpMethod.post,
        'artist',
        body: {..._newArtist}..remove('addOptions'),
      ),
      _send(
        HttpMethod.post,
        'artist',
        body: {..._newArtist, 'path': '/a/b'}..remove('rootFolderPath'),
      ),
      _send(
        HttpMethod.post,
        'artist',
        body: {..._newArtist, 'rootFolderPath': ''},
      ),
      _send(
        HttpMethod.post,
        'artist',
        body: {..._newArtist}..remove('rootFolderPath'),
      ),
      _send(
        HttpMethod.get,
        'filesystem',
        query: {
          'path': ['/music/'],
        },
      ),
      _send(
        HttpMethod.get,
        'filesystem',
        query: {
          'path': ['/music/'],
          'includeFiles': ['true'],
        },
      ),
      _send(
        HttpMethod.get,
        'filesystem',
        query: {
          'path': [''],
          'includeFiles': ['false'],
        },
      ),
      _send(HttpMethod.get, 'filesystem/type'),
      _send(HttpMethod.get, 'filesystem/mediafiles'),
      _send(HttpMethod.get, 'importlist/1'),
      _send(HttpMethod.get, 'importlist/schema'),
      _send(HttpMethod.get, 'importlistexclusion'),
      for (final method in [HttpMethod.post, HttpMethod.put])
        _send(method, 'importlist', body: <String, Object?>{'name': 'x'}),
      _send(HttpMethod.post, 'importlist/test', body: <String, Object?>{}),
      _send(HttpMethod.delete, 'importlist/1'),
      _send(HttpMethod.delete, 'artist/editor'),
      _send(
        HttpMethod.delete,
        'artist/editor',
        body: {
          'artistIds': [1],
          'deleteFiles': true,
        },
      ),
      _send(
        HttpMethod.delete,
        'artist/editor',
        body: {
          'artistIds': [1],
          'deleteFiles': true,
          'addImportListExclusion': true,
          'monitored': false,
        },
      ),
      _send(HttpMethod.post, 'command/1'),
      for (final method in [HttpMethod.post, HttpMethod.put])
        _send(
          method,
          method == HttpMethod.post ? 'artist' : 'artist/1',
          body: {'monitorNewItems': 'latest'},
        ),
      _send(
        HttpMethod.delete,
        'album/1',
        query: {
          'deleteFiles': ['false'],
        },
      ),
      _send(
        HttpMethod.post,
        'release',
        body: {'guid': 'g', 'indexerId': 1, 'downloadClientId': 2},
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

  test('permits the studio to monitor an artist and nothing else of it', () {
    const options = {'monitor': 'all'};
    Map<String, Object?> studio(Object? artist, [Map<String, Object?>? more]) =>
        {'artist': artist, 'monitoringOptions': options, ...?more};
    final permitted = [
      studio([
        {'id': 1},
      ]),
      studio([
        {'id': 1, 'monitored': true},
        {'id': 2, 'monitored': true},
      ]),
    ];
    final refused = [
      studio([
        {'id': 1, 'monitored': false},
      ]),
      studio([
        {'id': 1, 'monitored': 'yes'},
      ]),
      studio([
        {'id': 1, 'Monitored': true},
      ]),
      studio([
        {'id': 1, 'path': '/music'},
      ]),
      studio([
        {'id': 1, 'albums': <Object?>[]},
      ]),
      studio([
        {'monitored': true},
      ]),
      studio([
        {'id': 1},
        {'id': 2, 'monitored': false},
      ]),
      studio({'id': 1, 'monitored': true}),
      studio(<Object?>[]),
      studio(
        [
          {'id': 1},
        ],
        {'monitorNewItems': 'all'},
      ),
      {
        'artist': [
          {'id': 1, 'monitored': true},
        ],
      },
    ];
    for (final body in permitted) {
      expect(
        allowList.permits(_send(HttpMethod.post, 'albumstudio', body: body)),
        isTrue,
        reason: '$body',
      );
    }
    for (final body in refused) {
      expect(
        allowList.permits(_send(HttpMethod.post, 'albumstudio', body: body)),
        isFalse,
        reason: '$body',
      );
    }
    for (final method in [HttpMethod.put, HttpMethod.delete]) {
      expect(
        allowList.permits(_send(method, 'albumstudio', body: permitted.first)),
        isFalse,
      );
    }
  });

  test('every write is to the library or its activity', () {
    for (final entry in allowList.entries) {
      if (entry.method == HttpMethod.get) continue;
      expect(entry.path, startsWith('api/v1/'));
      expect(_writable, contains(entry.path.split('/')[2]), reason: entry.path);
    }
  });
}
