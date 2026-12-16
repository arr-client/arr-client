library;

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';

const _any = ParamRule.any();
const _id = ParamRule.nonEmpty();

const _flag = ParamRule.only({'True', 'False', 'true', 'false'});

const _exactFlag = ParamRule.only({'True', 'False'});

const _lowerFlag = ParamRule.only({'true', 'false'});

const _uploadExtensions = {
  '.srt',
  '.sub',
  '.smi',
  '.txt',
  '.ssa',
  '.ass',
  '.mpl',
  '.vtt',
};

const _page = {'start': _any, 'length': _any};

const _episode = {'seriesid': _id, 'episodeid': _id};
const _movie = {'radarrid': _id};

const _language = {'language': _id, 'forced': _flag, 'hi': _flag};

const _candidate = {
  'hi': _flag,
  'forced': _flag,
  'original_format': ParamRule.only({'True', 'False', '0', '1'}),
  'provider': _id,
  'subtitle': _id,
};

const _blacklistEntry = {'provider': _id, 'subs_id': _id};

const _blacklisted = {
  ..._blacklistEntry,
  'language': _id,
  'subtitles_path': _id,
};

final allowList = AllowList([
  AllowedRequest.read('api/system/status'),
  AllowedRequest.read('api/system/health'),
  AllowedRequest.read('api/system/tasks'),
  AllowedRequest.read('api/system/jobs'),
  AllowedRequest.read('api/system/releases'),
  AllowedRequest.read('api/system/logs'),
  AllowedRequest.read('api/series', query: {..._page, 'seriesid[]': _any}),
  AllowedRequest.read('api/movies', query: {..._page, 'radarrid[]': _any}),
  AllowedRequest.read(
    'api/episodes',
    query: {'seriesid[]': _any, 'episodeid[]': _any},
  ),
  for (final path in [
    'episodes/wanted',
    'movies/wanted',
    'episodes/history',
    'movies/history',
    'episodes/blacklist',
  ])
    AllowedRequest.read('api/$path', query: _page),
  AllowedRequest.read('api/movies/blacklist'),
  AllowedRequest.read(
    'api/episodes/history',
    query: {..._page, 'episodeid': _id},
  ),
  AllowedRequest.read('api/movies/history', query: {..._page, 'radarrid': _id}),
  AllowedRequest.read(
    'images/{series|movies}/MediaCover/{id}/{poster.jpg|poster-250.jpg|poster-500.jpg}',
  ),
  AllowedRequest.read(
    'api/history/stats',
    query: {
      'timeFrame': ParamRule.only({'week', 'month'}),
    },
  ),
  AllowedRequest.read('api/providers'),
  AllowedRequest.read('api/system/languages/profiles'),
  AllowedRequest.read('api/system/languages'),
  AllowedRequest.read('api/providers/episodes', query: {'episodeid': _id}),
  AllowedRequest.read('api/providers/movies', query: {'radarrid': _id}),
  for (final (path, ids) in [('episodes', _episode), ('movies', _movie)]) ...[
    AllowedRequest.write(
      HttpMethod.patch,
      'api/$path/subtitles',
      query: ids,
      body: const BodyRule.form(_language),
    ),
    AllowedRequest.write(
      HttpMethod.post,
      'api/$path/subtitles',
      query: ids,
      body: const BodyRule.multipart(
        {'language': _id, 'forced': _lowerFlag, 'hi': _lowerFlag},
        fileField: 'file',
        fileExtensions: _uploadExtensions,
      ),
    ),
    AllowedRequest.write(
      HttpMethod.delete,
      'api/$path/subtitles',
      query: ids,
      body: const BodyRule.form({..._language, 'path': _id}),
    ),
    AllowedRequest.write(
      HttpMethod.post,
      'api/$path/blacklist',
      query: ids,
      body: const BodyRule.form(_blacklisted),
    ),
    AllowedRequest.write(
      HttpMethod.delete,
      'api/$path/blacklist',
      body: const BodyRule.form(_blacklistEntry),
    ),
    AllowedRequest.write(
      HttpMethod.post,
      'api/providers/$path',
      query: ids,
      body: const BodyRule.form(_candidate),
    ),
  ],
  AllowedRequest.write(
    HttpMethod.patch,
    'api/subtitles',
    query: {
      'action': const ParamRule.only({'sync'}),
    },
    body: const BodyRule.form({
      'type': ParamRule.only({'episode', 'movie'}),
      'id': _id,
      'language': _id,
      'path': _id,
      'forced': _exactFlag,
      'hi': _exactFlag,
    }),
  ),
]);
