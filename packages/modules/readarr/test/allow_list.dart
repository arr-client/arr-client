library;

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';

const _any = ParamRule.any();
const _nonEmpty = ParamRule.nonEmpty();
const _flag = ParamRule.only({'true', 'false'}, required: false);
const _statedFlag = ParamRule.only({'true', 'false'});

const _paging = {
  'page': _any,
  'pageSize': _any,
  'sortKey': _any,
  'sortDirection': _any,
};

const _wantedSorts = ParamRule.only({
  'releaseDate',
  'books.title',
  'authorMetadata.sortName',
  'books.lastSearchTime',
});

const _embedded = {'includeAuthor': _flag, 'includeBook': _flag};

const _queueRemoval = {
  'removeFromClient': _statedFlag,
  'blocklist': _statedFlag,
  'skipRedownload': _flag,
};

const _deletion = {
  'deleteFiles': _statedFlag,
  'addImportListExclusion': _statedFlag,
};

const _ids = BodyRule.jsonObject({'ids': _nonEmpty});

const _newItems = {
  'monitorNewItems': ParamRule.only({'all', 'none', 'new'}, required: false),
};

AllowedRequest _command(
  String name,
  List<String> targets, {
  Map<String, ParamRule> fields = const {},
}) => AllowedRequest.write(
  HttpMethod.post,
  'api/v1/command',
  body: BodyRule.jsonObject({
    'name': ParamRule.only({name}),
    for (final target in targets) target: _nonEmpty,
    ...fields,
  }),
);

AllowedRequest _fileCommand(String name) => AllowedRequest.write(
  HttpMethod.post,
  'api/v1/command',
  body: BodyRule.jsonObject({
    'name': ParamRule.only({name}),
    'authorId': _nonEmpty,
    'files': _nonEmpty,
  }, closed: true),
);

const _bookRecord = {
  'id': ParamRule.nonEmpty(),
  'editions': ParamRule.any(required: true),
  'monitored': _statedFlag,
  'anyEditionOk': _flag,
  'added': _any,
  'author': _any,
  'authorId': _any,
  'authorTitle': _any,
  'disambiguation': _any,
  'foreignBookId': _any,
  'foreignEditionId': _any,
  'genres': _any,
  'grabbed': _any,
  'images': _any,
  'lastSearchTime': _any,
  'links': _any,
  'overview': _any,
  'pageCount': _any,
  'ratings': _any,
  'releaseDate': _any,
  'remoteCover': _any,
  'seriesTitle': _any,
  'statistics': _any,
  'title': _any,
  'titleSlug': _any,
};

AllowedRequest _wholeLibraryCommand(String name) => AllowedRequest.write(
  HttpMethod.post,
  'api/v1/command',
  body: BodyRule.jsonObject({
    'name': ParamRule.only({name}),
  }, closed: true),
);

final allowList = AllowList([
  for (final path in [
    'system/status',
    'health',
    'diskspace',
    'qualityprofile',
    'rootfolder',
    'tag',
    'language',
    'qualitydefinition',
    'system/task',
    'update',
    'config/naming',
    'config/metadataprovider',
    'command',
  ])
    AllowedRequest.read('api/v1/$path'),
  AllowedRequest.read(
    'api/v1/calendar',
    query: {
      'start': _any,
      'end': _any,
      'unmonitored': _flag,
      'includeAuthor': _flag,
      'tags': _any,
    },
  ),
  AllowedRequest.read(
    'api/v1/history',
    query: {
      ..._paging,
      ..._embedded,
      'eventType': ParamRule.only({
        '1',
        '3',
        '4',
        '5',
        '6',
        '9',
        '10',
      }, required: false),
      'bookId': _any,
      'downloadId': _any,
    },
  ),
  AllowedRequest.read(
    'api/v1/history/since',
    query: {'date': _nonEmpty, 'eventType': _any, ..._embedded},
  ),
  for (final list in ['missing', 'cutoff'])
    AllowedRequest.read(
      'api/v1/wanted/$list',
      query: {
        'page': _any,
        'pageSize': _any,
        'sortKey': _wantedSorts,
        'sortDirection': ParamRule.only({'ascending', 'descending'}),
        'includeAuthor': _flag,
        'monitored': _flag,
      },
    ),
  AllowedRequest.read(
    'api/v1/queue',
    query: {
      ..._paging,
      ..._embedded,
      'includeUnknownAuthorItems': const ParamRule.only({'true'}),
      'authorIds': _any,
      'protocol': _any,
      'quality': _any,
    },
  ),
  AllowedRequest.read(
    'api/v1/queue/details',
    query: {'authorId': _any, 'bookIds': _any, ..._embedded},
  ),
  AllowedRequest.read('api/v1/blocklist', query: {..._paging}),
  AllowedRequest.read('api/v1/release', query: {'bookId': _nonEmpty}),
  AllowedRequest.read('api/v1/release', query: {'authorId': _nonEmpty}),
  AllowedRequest.read('api/v1/command'),
  AllowedRequest.read('api/v1/command/{id}'),
  AllowedRequest.read('api/v1/log', query: {..._paging, 'level': _any}),
  AllowedRequest.read(
    'api/v1/manualimport',
    query: {
      'folder': _any,
      'downloadId': _any,
      'authorId': _any,
      'filterExistingFiles': _flag,
      'replaceExistingFiles': _flag,
    },
  ),
  AllowedRequest.read(
    'api/v1/mediacover/{author|book}/{id}/**',
    query: {'lastWrite': _any},
  ),

  AllowedRequest.read('api/v1/author'),
  AllowedRequest.read('api/v1/author/{id}'),
  AllowedRequest.read(
    'api/v1/book',
    query: {
      'authorId': _any,
      'bookIds': _any,
      'titleSlug': _any,
      'includeAllAuthorBooks': _flag,
    },
  ),
  AllowedRequest.read('api/v1/book/{id}'),
  AllowedRequest.read('api/v1/edition', query: {'bookId': _nonEmpty}),
  AllowedRequest.read('api/v1/series', query: {'authorId': _nonEmpty}),
  AllowedRequest.read(
    'api/v1/bookfile',
    query: {
      'authorId': _any,
      'bookId': _any,
      'bookFileIds': _any,
      'unmapped': ParamRule.only({'true'}, required: false),
    },
  ),
  AllowedRequest.read('api/v1/config/metadataprovider'),
  AllowedRequest.read(
    'api/v1/rename',
    query: {'authorId': _nonEmpty, 'bookId': _any},
  ),
  AllowedRequest.read('api/v1/retag', query: {'authorId': _nonEmpty}),
  AllowedRequest.read('api/v1/retag', query: {'bookId': _nonEmpty}),
  AllowedRequest.read('api/v1/metadataprofile'),
  AllowedRequest.read('api/v1/importlist'),
  AllowedRequest.read('api/v1/author/lookup', query: {'term': _nonEmpty}),
  AllowedRequest.read('api/v1/book/lookup', query: {'term': _nonEmpty}),
  AllowedRequest.read('api/v1/search', query: {'term': _nonEmpty}),
  AllowedRequest.read(
    'api/v1/history/author',
    query: {
      'authorId': _nonEmpty,
      'bookId': _any,
      'eventType': _any,
      ..._embedded,
    },
  ),

  AllowedRequest.write(
    HttpMethod.delete,
    'api/v1/queue/{id}',
    query: _queueRemoval,
  ),
  AllowedRequest.write(
    HttpMethod.delete,
    'api/v1/queue/bulk',
    query: _queueRemoval,
    body: _ids,
  ),
  AllowedRequest.write(HttpMethod.post, 'api/v1/queue/grab/{id}'),
  AllowedRequest.write(HttpMethod.post, 'api/v1/history/failed/{id}'),
  for (final target in const <List<String>>[
    [],
    ['bookId'],
    ['authorId'],
  ])
    AllowedRequest.write(
      HttpMethod.post,
      'api/v1/release',
      body: BodyRule.jsonObject({
        'guid': _nonEmpty,
        'indexerId': _nonEmpty,
        for (final field in target) field: _nonEmpty,
      }, closed: true),
    ),
  AllowedRequest.write(HttpMethod.delete, 'api/v1/blocklist/{id}'),
  AllowedRequest.write(HttpMethod.delete, 'api/v1/blocklist/bulk', body: _ids),

  _command('BookSearch', ['bookIds']),
  _command('AuthorSearch', ['authorId']),
  _command('RefreshAuthor', ['authorId']),
  _command('RefreshBook', ['bookId']),
  _command(
    'RescanFolders',
    ['folders', 'authorIds'],
    fields: const {
      'addNewAuthors': ParamRule.only({'false'}),
    },
  ),
  _command('RenameAuthor', ['authorIds']),
  AllowedRequest.write(
    HttpMethod.post,
    'api/v1/command',
    body: const BodyRule.jsonObject({
      'name': ParamRule.only({'RescanFolders'}),
      'addNewAuthors': ParamRule.only({'true'}),
      'filter': ParamRule.only({'matched'}),
    }, closed: true),
  ),
  _command(
    'ManualImport',
    ['files'],
    fields: const {
      'replaceExistingFiles': ParamRule.only({'false'}, required: false),
    },
  ),
  _wholeLibraryCommand('RefreshAuthor'),
  _wholeLibraryCommand('RssSync'),
  _wholeLibraryCommand('MissingBookSearch'),
  _fileCommand('RenameFiles'),
  _fileCommand('RetagFiles'),
  AllowedRequest.write(
    HttpMethod.post,
    'api/v1/manualimport',
    body: const BodyRule.json(),
  ),

  for (final kind in ['author', 'book']) ...[
    AllowedRequest.write(
      HttpMethod.post,
      'api/v1/$kind',
      body: BodyRule.jsonObject({if (kind == 'author') ..._newItems}),
    ),
    AllowedRequest.write(
      HttpMethod.put,
      'api/v1/$kind/{id}',
      body: kind == 'author'
          ? const BodyRule.jsonObject(_newItems)
          : const BodyRule.jsonObject(_bookRecord, closed: true),
    ),
    AllowedRequest.write(
      HttpMethod.delete,
      'api/v1/$kind/{id}',
      query: _deletion,
    ),
  ],
  AllowedRequest.write(
    HttpMethod.put,
    'api/v1/author/editor',
    body: const BodyRule.jsonObject({'authorIds': _nonEmpty, ..._newItems}),
  ),

  AllowedRequest.write(
    HttpMethod.put,
    'api/v1/book/monitor',
    body: const BodyRule.jsonObject({
      'bookIds': _nonEmpty,
      'monitored': _statedFlag,
    }, closed: true),
  ),
  AllowedRequest.write(
    HttpMethod.post,
    'api/v1/bookshelf',
    body: const BodyRule.jsonObject({'authors': _nonEmpty}),
  ),
  AllowedRequest.write(HttpMethod.delete, 'api/v1/bookfile/{id}'),
  AllowedRequest.write(
    HttpMethod.put,
    'api/v1/bookfile/editor',
    body: const BodyRule.jsonObject({
      'bookFileIds': _nonEmpty,
      'quality': _nonEmpty,
    }, closed: true),
  ),
]);
