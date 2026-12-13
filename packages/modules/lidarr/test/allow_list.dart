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
  'albums.title',
  'artists.sortName',
  'lastSearchTime',
});

const _embedded = {'includeArtist': _flag, 'includeAlbum': _flag};

const _queueRemoval = {
  'removeFromClient': _statedFlag,
  'blocklist': _statedFlag,
  'skipRedownload': _flag,
};

const _deletion = {
  'deleteFiles': _statedFlag,
  'addImportListExclusion': _statedFlag,
};

const _lookedUpArtistFields = [
  'added',
  'artistName',
  'artistMetadataId',
  'artistType',
  'cleanName',
  'disambiguation',
  'discogsId',
  'ended',
  'folder',
  'genres',
  'id',
  'images',
  'lastAlbum',
  'links',
  'nextAlbum',
  'overview',
  'ratings',
  'remotePoster',
  'sortName',
  'statistics',
  'status',
  'tadbId',
];

const _lookedUpAlbumFields = [
  'albumType',
  'anyReleaseOk',
  'artistId',
  'disambiguation',
  'duration',
  'genres',
  'grabbed',
  'images',
  'links',
  'media',
  'mediumCount',
  'overview',
  'profileId',
  'ratings',
  'releaseDate',
  'releases',
  'remoteCover',
  'secondaryTypes',
  'title',
];

const _ids = BodyRule.jsonObject({'ids': _nonEmpty});

const _albumRecord = {
  'id': _nonEmpty,
  'foreignAlbumId': _nonEmpty,
  'releases': _nonEmpty,
  'monitored': _statedFlag,
  'anyReleaseOk': _statedFlag,
  'title': _any,
  'disambiguation': _any,
  'overview': _any,
  'artistId': _any,
  'profileId': _any,
  'duration': _any,
  'albumType': _any,
  'secondaryTypes': _any,
  'mediumCount': _any,
  'ratings': _any,
  'releaseDate': _any,
  'genres': _any,
  'media': _any,
  'artist': _any,
  'images': _any,
  'links': _any,
  'lastSearchTime': _any,
  'statistics': _any,
  'grabbed': _any,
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

AllowedRequest _closedCommand(String name, List<String> targets) =>
    AllowedRequest.write(
      HttpMethod.post,
      'api/v1/command',
      body: BodyRule.jsonObject({
        'name': ParamRule.only({name}),
        for (final target in targets) target: _nonEmpty,
      }, closed: true),
    );

AllowedRequest _wholeLibraryCommand(
  String name, [
  Map<String, ParamRule> fields = const {},
]) => AllowedRequest.write(
  HttpMethod.post,
  'api/v1/command',
  body: BodyRule.jsonObject({
    'name': ParamRule.only({name}),
    ...fields,
  }, closed: true),
);

final allowList = AllowList([
  for (final path in [
    'system/status',
    'system/task',
    'update',
    'command',
    'health',
    'diskspace',
    'qualityprofile',
    'rootfolder',
    'tag',
    'language',
    'qualitydefinition',
  ])
    AllowedRequest.read('api/v1/$path'),
  AllowedRequest.read(
    'api/v1/log',
    query: {
      'page': _any,
      'pageSize': _any,
      'sortKey': ParamRule.only({'time'}),
      'sortDirection': ParamRule.only({'descending'}),
      'level': ParamRule.only({'info', 'warn', 'error'}, required: false),
    },
  ),
  AllowedRequest.read(
    'api/v1/calendar',
    query: {
      'start': _any,
      'end': _any,
      'unmonitored': _flag,
      'includeArtist': _flag,
      'tags': _any,
    },
  ),
  AllowedRequest.read(
    'api/v1/history',
    query: {
      ..._paging,
      ..._embedded,
      'includeTrack': _flag,
      'eventType': ParamRule.only({
        '1',
        '3',
        '4',
        '5',
        '6',
        '9',
        '10',
      }, required: false),
      'albumId': _any,
      'downloadId': _any,
      'artistIds': _any,
      'quality': _any,
    },
  ),
  AllowedRequest.read(
    'api/v1/history/since',
    query: {
      'date': _nonEmpty,
      'eventType': _any,
      ..._embedded,
      'includeTrack': _flag,
    },
  ),
  for (final list in ['missing', 'cutoff'])
    AllowedRequest.read(
      'api/v1/wanted/$list',
      query: {
        'page': _any,
        'pageSize': _any,
        'sortKey': _wantedSorts,
        'sortDirection': ParamRule.only({'ascending', 'descending'}),
        'includeArtist': _flag,
        'monitored': _flag,
      },
    ),
  AllowedRequest.read(
    'api/v1/queue',
    query: {
      ..._paging,
      ..._embedded,
      'includeUnknownArtistItems': const ParamRule.only({'true'}),
      'artistIds': _any,
      'protocol': _any,
      'quality': _any,
    },
  ),
  AllowedRequest.read(
    'api/v1/queue/details',
    query: {'artistId': _any, 'albumIds': _any, ..._embedded},
  ),
  AllowedRequest.read('api/v1/blocklist', query: {..._paging}),
  AllowedRequest.read('api/v1/release', query: {'albumId': _nonEmpty}),
  AllowedRequest.read('api/v1/release', query: {'artistId': _nonEmpty}),
  AllowedRequest.read('api/v1/command'),
  AllowedRequest.read('api/v1/command/{id}'),
  AllowedRequest.read(
    'api/v1/manualimport',
    query: {
      'folder': _any,
      'downloadId': _any,
      'artistId': _any,
      'filterExistingFiles': _flag,
      'replaceExistingFiles': _flag,
    },
  ),
  AllowedRequest.read(
    'api/v1/mediacover/{artist|album}/{id}/**',
    query: {'lastWrite': _any},
  ),

  AllowedRequest.read('api/v1/artist'),
  AllowedRequest.read('api/v1/artist', query: {'mbId': _nonEmpty}),
  AllowedRequest.read('api/v1/artist/{id}'),
  AllowedRequest.read(
    'api/v1/album',
    query: {
      'artistId': _any,
      'albumIds': _any,
      'includeAllArtistAlbums': _flag,
    },
  ),
  AllowedRequest.read('api/v1/album', query: {'foreignAlbumId': _nonEmpty}),
  AllowedRequest.read('api/v1/album/{id}'),
  AllowedRequest.read(
    'api/v1/track',
    query: {
      'artistId': _any,
      'albumId': _any,
      'albumReleaseId': _any,
      'trackIds': _any,
    },
  ),
  AllowedRequest.read(
    'api/v1/trackfile',
    query: {'artistId': _any, 'albumId': _any, 'trackFileIds': _any},
  ),
  AllowedRequest.read(
    'api/v1/rename',
    query: {'artistId': _nonEmpty, 'albumId': _any},
  ),
  AllowedRequest.read(
    'api/v1/retag',
    query: {'artistId': _nonEmpty, 'albumId': _any},
  ),
  AllowedRequest.read('api/v1/config/naming'),
  AllowedRequest.read('api/v1/config/metadataprovider'),
  AllowedRequest.read('api/v1/metadataprofile'),
  AllowedRequest.read('api/v1/importlist'),
  AllowedRequest.read(
    'api/v1/filesystem',
    query: {
      'path': _nonEmpty,
      'includeFiles': ParamRule.only({'false'}),
    },
  ),
  AllowedRequest.read('api/v1/artist/lookup', query: {'term': _nonEmpty}),
  AllowedRequest.read('api/v1/album/lookup', query: {'term': _nonEmpty}),
  AllowedRequest.read(
    'api/v1/history/artist',
    query: {
      'artistId': _nonEmpty,
      'albumId': _any,
      'eventType': _any,
      ..._embedded,
      'includeTrack': _flag,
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
    ['albumId'],
    ['artistId'],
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

  _closedCommand('AlbumSearch', ['albumIds']),
  _command('ArtistSearch', ['artistId']),
  _command('RefreshArtist', ['artistIds']),
  _wholeLibraryCommand('RefreshArtist'),
  _wholeLibraryCommand('RssSync'),
  _wholeLibraryCommand('MissingAlbumSearch', {
    'monitored': ParamRule.only({'true'}),
  }),
  _closedCommand('RenameArtist', ['artistIds']),
  _closedCommand('RenameFiles', ['artistId', 'files']),
  _closedCommand('RetagFiles', ['artistId', 'files']),
  _command('RefreshAlbum', ['albumId']),
  _command(
    'RescanFolders',
    ['folders', 'artistIds'],
    fields: const {
      'addNewArtists': ParamRule.only({'false'}),
    },
  ),
  _command('ManualImport', ['files']),
  AllowedRequest.write(
    HttpMethod.post,
    'api/v1/manualimport',
    body: const BodyRule.json(),
  ),

  AllowedRequest.write(
    HttpMethod.post,
    'api/v1/artist',
    body: BodyRule.jsonObject({
      'foreignArtistId': _nonEmpty,
      'rootFolderPath': _nonEmpty,
      'qualityProfileId': _nonEmpty,
      'addOptions': _nonEmpty,
      'path': _any,
      'monitorNewItems': ParamRule.only({
        'all',
        'none',
        'new',
      }, required: false),
      'metadataProfileId': _any,
      'tags': _any,
      'monitored': _any,
      for (final key in _lookedUpArtistFields) key: _any,
    }, closed: true),
  ),
  AllowedRequest.write(
    HttpMethod.put,
    'api/v1/artist/{id}',
    body: const BodyRule.jsonObject({
      'monitorNewItems': ParamRule.only({
        'all',
        'none',
        'new',
      }, required: false),
    }),
  ),
  for (final kind in ['artist', 'album']) ...[
    if (kind == 'album') ...[
      AllowedRequest.write(
        HttpMethod.post,
        'api/v1/album',
        body: BodyRule.jsonObject({
          'foreignAlbumId': _any,
          'artist': _nonEmpty,
          'addOptions': _nonEmpty,
          'monitored': _statedFlag,
          for (final key in _lookedUpAlbumFields) key: _any,
        }, closed: true),
      ),
      AllowedRequest.write(
        HttpMethod.put,
        'api/v1/album/{id}',
        body: const BodyRule.jsonObject(_albumRecord, closed: true),
      ),
    ],
    AllowedRequest.write(
      HttpMethod.delete,
      'api/v1/$kind/{id}',
      query: _deletion,
    ),
  ],
  AllowedRequest.write(
    HttpMethod.put,
    'api/v1/artist/editor',
    body: const BodyRule.jsonObject({'artistIds': _nonEmpty}),
  ),

  AllowedRequest.write(
    HttpMethod.delete,
    'api/v1/artist/editor',
    body: const BodyRule.jsonObject({
      'artistIds': _nonEmpty,
      'deleteFiles': _statedFlag,
      'addImportListExclusion': _statedFlag,
    }, closed: true),
  ),
  AllowedRequest.write(
    HttpMethod.put,
    'api/v1/album/monitor',
    body: const BodyRule.jsonObject({
      'albumIds': _nonEmpty,
      'monitored': _statedFlag,
    }, closed: true),
  ),
  AllowedRequest.write(
    HttpMethod.post,
    'api/v1/albumstudio',
    body: const BodyRule.jsonObject(
      {'artist': _nonEmpty, 'monitoringOptions': _nonEmpty},
      closed: true,
      items: {
        'artist': BodyRule.jsonObject({
          'id': _nonEmpty,
          'monitored': ParamRule.only({'true'}, required: false),
        }, closed: true),
      },
    ),
  ),
  AllowedRequest.write(HttpMethod.delete, 'api/v1/trackfile/{id}'),
  AllowedRequest.write(
    HttpMethod.put,
    'api/v1/trackfile/editor',
    body: const BodyRule.jsonObject({
      'trackFileIds': _nonEmpty,
      'quality': _nonEmpty,
    }, closed: true),
  ),
]);
