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
        _send(HttpMethod.post, 'artist', body: {'monitorNewItems': choice}),
        _send(HttpMethod.put, 'artist/1', body: {'monitorNewItems': choice}),
      ],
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

  test('every write is to the library or its activity', () {
    for (final entry in allowList.entries) {
      if (entry.method == HttpMethod.get) continue;
      expect(entry.path, startsWith('api/v1/'));
      expect(_writable, contains(entry.path.split('/')[2]), reason: entry.path);
    }
  });
}
