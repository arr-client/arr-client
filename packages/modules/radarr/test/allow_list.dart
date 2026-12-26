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

const _queueRemoval = {
  'removeFromClient': _statedFlag,
  'blocklist': _statedFlag,
  'skipRedownload': _flag,
};

const _wantedSorts = ParamRule.only({
  'movieMetadata.sortTitle',
  'movieMetadata.inCinemas',
  'movieMetadata.digitalRelease',
  'movieMetadata.physicalRelease',
  'movies.added',
  'movies.lastSearchTime',
});

const _ids = BodyRule.jsonObject({'ids': _nonEmpty});

AllowedRequest _command(String name, String target) => AllowedRequest.write(
  HttpMethod.post,
  'api/v3/command',
  body: BodyRule.jsonObject({
    'name': ParamRule.only({name}),
    target: _nonEmpty,
  }),
);

AllowedRequest _closedCommand(String name, List<String> targets) =>
    AllowedRequest.write(
      HttpMethod.post,
      'api/v3/command',
      body: BodyRule.jsonObject({
        'name': ParamRule.only({name}),
        for (final target in targets) target: _nonEmpty,
      }, closed: true),
    );

AllowedRequest _wholeLibraryCommand(String name) => AllowedRequest.write(
  HttpMethod.post,
  'api/v3/command',
  body: BodyRule.jsonObject({
    'name': ParamRule.only({name}),
  }, closed: true),
);

final allowList = AllowList([
  for (final path in [
    'system/status',
    'system/task',
    'update',
    'importlist',
    'importlist/movie',
    'health',
    'diskspace',
    'qualityprofile',
    'rootfolder',
    'tag',
    'language',
    'qualitydefinition',
  ])
    AllowedRequest.read('api/v3/$path'),
  AllowedRequest.read(
    'api/v3/log',
    query: {
      'page': _any,
      'pageSize': _any,
      'sortKey': ParamRule.only({'time'}),
      'sortDirection': ParamRule.only({'descending'}),
      'level': ParamRule.only({'info', 'warn', 'error'}, required: false),
    },
  ),
  AllowedRequest.read(
    'api/v3/calendar',
    query: {'start': _any, 'end': _any, 'unmonitored': _flag, 'tags': _any},
  ),
  AllowedRequest.read(
    'api/v3/history',
    query: {
      ..._paging,
      'includeMovie': _flag,
      'eventType': _any,
      'downloadId': _any,
      'movieIds': _any,
      'languages': _any,
      'quality': _any,
    },
  ),
  AllowedRequest.read(
    'api/v3/history/since',
    query: {'date': _nonEmpty, 'eventType': _any, 'includeMovie': _flag},
  ),
  for (final path in ['wanted/missing', 'wanted/cutoff'])
    AllowedRequest.read(
      'api/v3/$path',
      query: {
        'page': _any,
        'pageSize': _any,
        'sortKey': _wantedSorts,
        'sortDirection': ParamRule.only({'ascending', 'descending'}),
        'monitored': _flag,
      },
    ),
  AllowedRequest.read(
    'api/v3/queue',
    query: {
      ..._paging,
      'includeUnknownMovieItems': const ParamRule.only({'true'}),
      'includeMovie': _flag,
      'movieIds': _any,
      'protocol': _any,
      'languages': _any,
      'quality': _any,
      'status': _any,
    },
  ),
  AllowedRequest.read(
    'api/v3/queue/details',
    query: {'movieId': _any, 'includeMovie': _flag},
  ),
  AllowedRequest.read(
    'api/v3/blocklist',
    query: {..._paging, 'movieIds': _any, 'protocols': _any},
  ),
  AllowedRequest.read('api/v3/release', query: {'movieId': _nonEmpty}),
  AllowedRequest.read('api/v3/command'),
  AllowedRequest.read('api/v3/command/{id}'),
  AllowedRequest.read(
    'api/v3/manualimport',
    query: {
      'folder': _any,
      'downloadId': _any,
      'movieId': _any,
      'filterExistingFiles': _flag,
    },
  ),
  AllowedRequest.read(
    'api/v3/mediacover/{movieId}/**',
    query: {'h': _any, 'lastWrite': _any},
  ),

  AllowedRequest.read('api/v3/movie', query: {'tmdbId': _any}),
  AllowedRequest.read('api/v3/movie/{id}'),
  AllowedRequest.read(
    'api/v3/moviefile',
    query: {'movieId': _any, 'movieFileIds': _any},
  ),
  AllowedRequest.read('api/v3/credit', query: {'movieId': _nonEmpty}),
  AllowedRequest.read('api/v3/config/naming'),
  AllowedRequest.read('api/v3/rename', query: {'movieId': _nonEmpty}),
  AllowedRequest.read('api/v3/movie/lookup', query: {'term': _nonEmpty}),
  AllowedRequest.read(
    'api/v3/history/movie',
    query: {'movieId': _nonEmpty, 'eventType': _any, 'includeMovie': _flag},
  ),

  AllowedRequest.write(
    HttpMethod.delete,
    'api/v3/queue/{id}',
    query: _queueRemoval,
  ),
  AllowedRequest.write(
    HttpMethod.delete,
    'api/v3/queue/bulk',
    query: _queueRemoval,
    body: _ids,
  ),
  AllowedRequest.write(HttpMethod.post, 'api/v3/queue/grab/{id}'),
  AllowedRequest.write(HttpMethod.post, 'api/v3/history/failed/{id}'),
  for (final target in const <List<String>>[
    [],
    ['movieId'],
  ])
    AllowedRequest.write(
      HttpMethod.post,
      'api/v3/release',
      body: BodyRule.jsonObject({
        'guid': _nonEmpty,
        'indexerId': _nonEmpty,
        for (final field in target) field: _nonEmpty,
      }, closed: true),
    ),
  AllowedRequest.write(HttpMethod.delete, 'api/v3/blocklist/{id}'),
  AllowedRequest.write(HttpMethod.delete, 'api/v3/blocklist/bulk', body: _ids),

  _command('MoviesSearch', 'movieIds'),
  _command('RefreshMovie', 'movieIds'),
  for (final name in ['RefreshMovie', 'RssSync', 'MissingMoviesSearch'])
    _wholeLibraryCommand(name),
  _command('RescanMovie', 'movieId'),
  _command('ManualImport', 'files'),
  _closedCommand('RenameFiles', ['movieId', 'files']),
  _closedCommand('RenameMovie', ['movieIds']),
  _closedCommand('RefreshCollections', ['collectionIds']),
  AllowedRequest.read('api/v3/collection'),
  AllowedRequest.read('api/v3/extrafile', query: {'movieId': _nonEmpty}),
  AllowedRequest.write(
    HttpMethod.put,
    'api/v3/collection',
    body: const BodyRule.jsonObject({
      'collectionIds': _nonEmpty,
      'monitored': _statedFlag,
    }, closed: true),
  ),
  AllowedRequest.write(
    HttpMethod.post,
    'api/v3/manualimport',
    body: const BodyRule.json(),
  ),

  AllowedRequest.write(
    HttpMethod.post,
    'api/v3/movie',
    body: const BodyRule.jsonObject({
      'tmdbId': _nonEmpty,
      'rootFolderPath': _nonEmpty,
      'qualityProfileId': _nonEmpty,
      'addOptions': _nonEmpty,
      'path': _any,
    }),
  ),
  AllowedRequest.write(
    HttpMethod.put,
    'api/v3/movie/{id}',
    body: const BodyRule.jsonObject({}),
  ),
  AllowedRequest.write(
    HttpMethod.delete,
    'api/v3/movie/{id}',
    query: {'deleteFiles': _statedFlag, 'addImportExclusion': _statedFlag},
  ),
  AllowedRequest.write(
    HttpMethod.put,
    'api/v3/movie/editor',
    body: const BodyRule.jsonObject({'movieIds': _nonEmpty}),
  ),
  AllowedRequest.write(
    HttpMethod.delete,
    'api/v3/movie/editor',
    body: const BodyRule.jsonObject({
      'movieIds': _nonEmpty,
      'deleteFiles': _statedFlag,
      'addImportExclusion': _statedFlag,
    }, closed: true),
  ),
  AllowedRequest.write(HttpMethod.delete, 'api/v3/moviefile/{id}'),
  AllowedRequest.write(
    HttpMethod.put,
    'api/v3/moviefile/editor',
    body: const BodyRule.jsonObject({
      'movieFileIds': _nonEmpty,
      'quality': _any,
      'languages': _any,
      'releaseGroup': _any,
    }, closed: true),
  ),
]);
