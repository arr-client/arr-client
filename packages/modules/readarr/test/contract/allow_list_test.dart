import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';

const _writable = {
  'author',
  'blocklist',
  'book',
  'bookfile',
  'bookshelf',
  'command',
  'history',
  'manualimport',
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
          'includeUnknownAuthorItems': ['true'],
        },
      ),
      _send(
        HttpMethod.post,
        'command',
        body: {
          'name': 'BookSearch',
          'bookIds': [1],
        },
      ),
      _send(
        HttpMethod.post,
        'command',
        body: {
          'name': 'RescanFolders',
          'folders': ['/books/a'],
          'authorIds': [1],
          'addNewAuthors': false,
        },
      ),
      _send(
        HttpMethod.post,
        'command',
        body: {
          'name': 'RescanFolders',
          'addNewAuthors': true,
          'filter': 'matched',
        },
      ),
      _send(
        HttpMethod.get,
        'bookfile',
        query: {
          'unmapped': ['true'],
        },
      ),
      _send(
        HttpMethod.get,
        'series',
        query: {
          'authorId': ['1'],
        },
      ),
      for (final name in ['RefreshAuthor', 'RssSync', 'MissingBookSearch'])
        _send(HttpMethod.post, 'command', body: {'name': name}),
      _send(
        HttpMethod.post,
        'command',
        body: {
          'name': 'RenameAuthor',
          'authorIds': [1],
        },
      ),
      _send(HttpMethod.get, 'config/metadataprovider'),
      for (final name in ['RenameFiles', 'RetagFiles'])
        _send(
          HttpMethod.post,
          'command',
          body: {
            'name': name,
            'authorId': 1,
            'files': [3],
          },
        ),
      _send(
        HttpMethod.put,
        'bookfile/editor',
        body: {
          'bookFileIds': [3],
          'quality': {
            'quality': {'id': 10, 'name': 'MP3'},
          },
        },
      ),
      _send(
        HttpMethod.put,
        'book/1',
        body: {'id': 1, 'monitored': true, 'editions': <Object?>[]},
      ),
      for (final path in [
        'system/task',
        'update',
        'command',
        'log',
        'config/naming',
      ])
        _send(HttpMethod.get, path),
      for (final kind in ['author', 'book'])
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
        'config/development',
        'config/host',
        'config/metadataprovider',
        'config/metadataprovider/1',
        'config/naming',
        'config/naming/1',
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
      _send(HttpMethod.get, 'system/backup'),
      _send(HttpMethod.post, 'system/shutdown'),
      _send(HttpMethod.post, 'update'),
      for (final name in [
        'ApplicationUpdate',
        'Backup',
        'CutoffUnmetBookSearch',
      ])
        _send(HttpMethod.post, 'command', body: {'name': name}),
      for (final body in <Map<String, Object?>>[
        {'name': 'RefreshAuthor', 'authorId': null},
        {'name': 'RssSync', 'authorId': 1},
        {'name': 'MissingBookSearch', 'authorId': 1},
        {'name': 'RefreshBook'},
        {'name': 'RefreshBook', 'bookId': null},
        {'name': 'BookSearch', 'bookIds': <int>[]},
        {'name': 'AuthorSearch', 'authorId': null},
        {'name': 'RescanFolders', 'addNewAuthors': false},
        {'name': 'RescanFolders', 'addNewAuthors': true},
        {'name': 'RescanFolders', 'addNewAuthors': true, 'filter': 'none'},
        {
          'name': 'RescanFolders',
          'addNewAuthors': true,
          'filter': 'matched',
          'folders': ['/typed'],
        },
        {
          'name': 'ManualImport',
          'files': [
            {'path': '/books/a.epub'},
          ],
          'replaceExistingFiles': true,
        },
        {
          'name': 'RescanFolders',
          'authorIds': [1],
          'addNewAuthors': false,
        },
        {
          'name': 'RescanFolders',
          'folders': ['/books/a'],
          'authorIds': [1],
        },
      ])
        _send(HttpMethod.post, 'command', body: body),
      for (final name in ['RenameFiles', 'RetagFiles'])
        for (final body in <Map<String, Object?>>[
          {'name': name, 'authorId': 1},
          {'name': name, 'authorId': 1, 'files': <int>[]},
          {
            'name': name,
            'files': [3],
          },
          {
            'name': name,
            'authorId': 1,
            'files': [3],
            'embedMetadata': true,
          },
        ])
          _send(HttpMethod.post, 'command', body: body),
      for (final name in ['RetagAuthor'])
        _send(
          HttpMethod.post,
          'command',
          body: {
            'name': name,
            'authorIds': [1],
          },
        ),
      for (final body in <Map<String, Object?>>[
        {
          'bookFileIds': <int>[],
          'quality': {'quality': <String, Object?>{}},
        },
        {
          'bookFileIds': [3],
        },
        {
          'bookFileIds': [3],
          'quality': {'quality': <String, Object?>{}},
          'path': '/books/a.mp3',
        },
      ])
        _send(HttpMethod.put, 'bookfile/editor', body: body),
      _send(HttpMethod.put, 'bookfile/3', body: <String, Object?>{}),
      for (final field in ['path', 'rootFolderPath'])
        _send(
          HttpMethod.put,
          'book/1',
          body: {
            'id': 1,
            'monitored': true,
            'editions': <Object?>[],
            field: '/books',
          },
        ),
      _send(
        HttpMethod.get,
        'retag',
        query: {
          'authorId': ['1'],
          'bookId': ['1'],
        },
      ),
      _send(HttpMethod.get, 'rename'),
      _send(HttpMethod.get, 'release'),
      _send(HttpMethod.get, 'series'),
      _send(HttpMethod.post, 'series'),
      _send(HttpMethod.get, 'queue'),
      _send(HttpMethod.delete, 'author/1'),
      _send(
        HttpMethod.delete,
        'book/1',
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

  test('takes only the three words for new books', () {
    for (final (method, path) in [
      (HttpMethod.post, 'author'),
      (HttpMethod.put, 'author/1'),
    ]) {
      for (final choice in ['all', 'none', 'new']) {
        expect(
          allowList.permits(
            _send(method, path, body: {'monitorNewItems': choice}),
          ),
          isTrue,
          reason: '$path $choice',
        );
      }
      expect(
        allowList.permits(
          _send(method, path, body: {'monitorNewItems': 'latest'}),
        ),
        isFalse,
        reason: path,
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
