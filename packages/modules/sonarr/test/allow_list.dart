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
  'series.sortTitle',
  'episodes.airDateUtc',
  'episodes.lastSearchTime',
});

const _queueSorts = ParamRule.only({
  'series.sortTitle',
  'episode',
  'episode.title',
  'episode.airDateUtc',
  'languages',
  'quality',
  'status',
  'protocol',
  'indexer',
  'downloadClient',
  'title',
  'progress',
  'timeleft',
  'estimatedCompletionTime',
  'added',
  'size',
}, required: false);

const _queueRemoval = {
  'removeFromClient': _statedFlag,
  'blocklist': _statedFlag,
  'skipRedownload': _flag,
};

const _historyEvents = ParamRule.only({
  '1',
  '3',
  '4',
  '5',
  '6',
  '7',
}, required: false);

const _blocklistProtocols = ParamRule.only({
  'torrent',
  'usenet',
}, required: false);

const _ids = BodyRule.jsonObject({'ids': _nonEmpty});

AllowedRequest _closedCommand(String name, List<String> targets) =>
    AllowedRequest.write(
      HttpMethod.post,
      'api/v3/command',
      body: BodyRule.jsonObject({
        'name': ParamRule.only({name}),
        for (final target in targets) target: _nonEmpty,
      }, closed: true),
    );

AllowedRequest _command(String name, List<String> targets) =>
    AllowedRequest.write(
      HttpMethod.post,
      'api/v3/command',
      body: BodyRule.jsonObject({
        'name': ParamRule.only({name}),
        for (final target in targets) target: _nonEmpty,
      }),
    );

AllowedRequest _wholeLibraryCommand(
  String name, [
  Map<String, ParamRule> fields = const {},
]) => AllowedRequest.write(
  HttpMethod.post,
  'api/v3/command',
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
    'importlist',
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
    query: {
      'start': _any,
      'end': _any,
      'unmonitored': _flag,
      'includeSeries': _flag,
      'includeEpisodeFile': _flag,
      'includeEpisodeImages': _flag,
      'tags': _any,
    },
  ),
  AllowedRequest.read(
    'api/v3/history',
    query: {
      ..._paging,
      'includeSeries': _flag,
      'includeEpisode': _flag,
      'eventType': _historyEvents,
      'episodeId': _any,
      'downloadId': _any,
      'seriesIds': _any,
      'languages': _any,
      'quality': _any,
    },
  ),
  AllowedRequest.read(
    'api/v3/history/since',
    query: {
      'date': _nonEmpty,
      'eventType': _any,
      'includeSeries': _flag,
      'includeEpisode': _flag,
    },
  ),
  AllowedRequest.read(
    'api/v3/wanted/missing',
    query: {
      ..._paging,
      'sortKey': _wantedSorts,
      'includeSeries': _flag,
      'includeImages': _flag,
      'monitored': _flag,
    },
  ),
  AllowedRequest.read(
    'api/v3/wanted/cutoff',
    query: {
      ..._paging,
      'sortKey': _wantedSorts,
      'includeSeries': _flag,
      'includeEpisodeFile': _flag,
      'includeImages': _flag,
      'monitored': _flag,
    },
  ),
  AllowedRequest.read(
    'api/v3/queue',
    query: {
      ..._paging,
      'sortKey': _queueSorts,
      'includeUnknownSeriesItems': const ParamRule.only({'true'}),
      'includeSeries': _flag,
      'includeEpisode': _flag,
      'seriesIds': _any,
      'protocol': _any,
      'languages': _any,
      'quality': _any,
      'status': _any,
    },
  ),
  AllowedRequest.read(
    'api/v3/queue/details',
    query: {
      'seriesId': _any,
      'episodeIds': _any,
      'includeSeries': _flag,
      'includeEpisode': _flag,
    },
  ),
  AllowedRequest.read(
    'api/v3/blocklist',
    query: {..._paging, 'seriesIds': _any, 'protocols': _blocklistProtocols},
  ),
  AllowedRequest.read('api/v3/release', query: {'episodeId': _nonEmpty}),
  AllowedRequest.read(
    'api/v3/release',
    query: {'seriesId': _nonEmpty, 'seasonNumber': _nonEmpty},
  ),
  AllowedRequest.read('api/v3/command'),
  AllowedRequest.read('api/v3/command/{id}'),
  AllowedRequest.read(
    'api/v3/manualimport',
    query: {
      'folder': _any,
      'downloadId': _any,
      'seriesId': _any,
      'seasonNumber': _any,
      'filterExistingFiles': _flag,
    },
  ),
  AllowedRequest.read(
    'api/v3/mediacover/{seriesId}/**',
    query: {'h': _any, 'lastWrite': _any},
  ),

  AllowedRequest.read(
    'api/v3/series',
    query: {'tvdbId': _any, 'includeSeasonImages': _flag},
  ),
  AllowedRequest.read(
    'api/v3/series/{id}',
    query: {'includeSeasonImages': _flag},
  ),
  AllowedRequest.read(
    'api/v3/episode',
    query: {
      'seriesId': _any,
      'seasonNumber': _any,
      'episodeIds': _any,
      'episodeFileId': _any,
      'includeSeries': _flag,
      'includeEpisodeFile': _flag,
      'includeImages': _flag,
    },
  ),
  AllowedRequest.read(
    'api/v3/episodefile',
    query: {'seriesId': _any, 'episodeFileIds': _any},
  ),
  AllowedRequest.read(
    'api/v3/rename',
    query: {'seriesId': _nonEmpty, 'seasonNumber': _any},
  ),
  AllowedRequest.read('api/v3/config/naming'),
  AllowedRequest.read('api/v3/series/lookup', query: {'term': _nonEmpty}),
  AllowedRequest.read(
    'api/v3/history/series',
    query: {
      'seriesId': _nonEmpty,
      'seasonNumber': _any,
      'eventType': _any,
      'includeSeries': _flag,
      'includeEpisode': _flag,
    },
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
    ['episodeId'],
    ['seriesId', 'seasonNumber'],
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
  AllowedRequest.write(
    HttpMethod.post,
    'api/v3/release',
    body: BodyRule.jsonObject({
      'guid': _nonEmpty,
      'indexerId': _nonEmpty,
      'seriesId': _nonEmpty,
      'episodeIds': _nonEmpty,
      'quality': _nonEmpty,
      'languages': _any,
      'shouldOverride': ParamRule.only({'true'}),
    }, closed: true),
  ),
  AllowedRequest.write(HttpMethod.delete, 'api/v3/blocklist/{id}'),
  AllowedRequest.write(HttpMethod.delete, 'api/v3/blocklist/bulk', body: _ids),

  _command('EpisodeSearch', ['episodeIds']),
  _command('SeasonSearch', ['seriesId', 'seasonNumber']),
  _command('SeriesSearch', ['seriesId']),
  _command('RefreshSeries', ['seriesIds']),
  _wholeLibraryCommand('RefreshSeries'),
  _wholeLibraryCommand('RssSync'),
  _wholeLibraryCommand('MissingEpisodeSearch', {
    'monitored': ParamRule.only({'true'}),
  }),
  _command('RescanSeries', ['seriesId']),
  _command('ManualImport', ['files']),
  _closedCommand('RenameFiles', ['seriesId', 'files']),
  _closedCommand('RenameSeries', ['seriesIds']),
  AllowedRequest.write(
    HttpMethod.post,
    'api/v3/manualimport',
    body: const BodyRule.json(),
  ),

  AllowedRequest.write(
    HttpMethod.post,
    'api/v3/series',
    body: const BodyRule.jsonObject({
      'tvdbId': _nonEmpty,
      'rootFolderPath': _nonEmpty,
      'qualityProfileId': _nonEmpty,
      'addOptions': _nonEmpty,
      'path': _any,
    }),
  ),
  AllowedRequest.write(
    HttpMethod.put,
    'api/v3/series/{id}',
    body: const BodyRule.jsonObject({}),
  ),
  AllowedRequest.write(
    HttpMethod.delete,
    'api/v3/series/{id}',
    query: {'deleteFiles': _statedFlag, 'addImportListExclusion': _statedFlag},
  ),
  AllowedRequest.write(
    HttpMethod.delete,
    'api/v3/series/editor',
    body: const BodyRule.jsonObject({
      'seriesIds': _nonEmpty,
      'deleteFiles': _statedFlag,
      'addImportListExclusion': _statedFlag,
    }, closed: true),
  ),
  AllowedRequest.write(
    HttpMethod.put,
    'api/v3/series/editor',
    body: const BodyRule.jsonObject({
      'seriesIds': _nonEmpty,
      'monitored': _flag,
      'monitorNewItems': ParamRule.only({'all', 'none'}, required: false),
      'seriesType': ParamRule.only({
        'standard',
        'daily',
        'anime',
      }, required: false),
      'seasonFolder': _flag,
      'qualityProfileId': _any,
      'tags': _any,
      'applyTags': ParamRule.only({
        'add',
        'remove',
        'replace',
      }, required: false),
    }, closed: true),
  ),

  AllowedRequest.write(
    HttpMethod.put,
    'api/v3/episode/monitor',
    body: const BodyRule.jsonObject({
      'episodeIds': _nonEmpty,
      'monitored': _statedFlag,
    }),
  ),
  AllowedRequest.write(
    HttpMethod.post,
    'api/v3/seasonpass',
    body: const BodyRule.jsonObject({
      'series': _nonEmpty,
      'monitoringOptions': _nonEmpty,
    }, closed: true),
  ),
  AllowedRequest.write(HttpMethod.delete, 'api/v3/episodefile/{id}'),
  AllowedRequest.write(
    HttpMethod.delete,
    'api/v3/episodefile/bulk',
    body: const BodyRule.jsonObject({
      'episodeFileIds': _nonEmpty,
    }, closed: true),
  ),
  AllowedRequest.write(
    HttpMethod.put,
    'api/v3/episodefile/bulk',
    body: const BodyRule.jsonObjects({
      'id': _nonEmpty,
      'quality': _any,
      'languages': _any,
      'releaseGroup': _any,
    }, closed: true),
  ),
]);
