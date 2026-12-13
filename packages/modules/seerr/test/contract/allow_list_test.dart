import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';

ServiceRequest _request(
  HttpMethod method,
  String path, {
  Map<String, List<String>> query = const {},
  Object? body,
}) => ServiceRequest(
  method,
  path,
  query: query,
  body: body == null ? null : JsonBody(body),
);

ServiceRequest _get(
  String path, {
  Map<String, List<String>> query = const {},
}) => _request(HttpMethod.get, 'api/v1/$path', query: query);

ServiceRequest _post(String path, [Object? body]) =>
    _request(HttpMethod.post, 'api/v1/$path', body: body);

const _paging = {
  'take': ['20'],
  'skip': ['0'],
};

const _first = {
  'page': ['1'],
};

const _secret =
    'ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789';

const _movie = {'mediaType': 'movie', 'mediaId': 19, 'is4k': false};

void main() {
  test('permits what the contract lists', () {
    final listed = [
      _request(HttpMethod.get, 'imageproxy/tmdb/t/p/w500/poster.jpg'),
      _request(HttpMethod.get, 'imageproxy/t/p/w500/poster.jpg'),
      _get('auth/me'),
      _get('status'),
      _get(
        'status',
        query: {
          'checkUpdateAvailable': ['false'],
        },
      ),
      _get('settings/public'),
      _get(
        'search',
        query: {
          'query': ['a'],
          'page': ['2'],
        },
      ),
      _get('discover/trending'),
      _get('discover/movies'),
      _get('discover/tv'),
      _get('discover/movies/upcoming'),
      _get('discover/tv/upcoming'),
      _get('genres/tv'),
      _get('genres/movie'),
      _get('discover/tv/genre/18', query: _first),
      _get('discover/movies/genre/28', query: _first),
      _get('discover/tv/network/213', query: _first),
      _get('discover/movies/studio/420', query: _first),
      _get('movie/19'),
      _get('tv/1100'),
      _get('tv/1100/season/1'),
      _get(
        'tv/1100/recommendations',
        query: {
          'page': ['1'],
        },
      ),
      _get('movie/19/recommendations'),
      _get('movie/155/similar'),
      _get('movie/155/similar', query: _first),
      _get('tv/1396/similar', query: _first),
      _get('collection/263'),
      _get('person/525'),
      _get('person/525/combined_credits'),
      _get('user/2/quota'),
      _get('request', query: _paging),
      _get('request/count'),
      for (final filter in [
        'pending',
        'approved',
        'processing',
        'completed',
        'available',
        'failed',
      ])
        _get(
          'request',
          query: {
            ..._paging,
            'filter': [filter],
          },
        ),
      _get(
        'request',
        query: {
          ..._paging,
          'mediaType': ['movie'],
        },
      ),
      _get(
        'request',
        query: {
          ..._paging,
          'mediaType': ['tv'],
        },
      ),
      _get(
        'request',
        query: {
          ..._paging,
          'sort': ['modified'],
        },
      ),
      _get(
        'request',
        query: {
          ..._paging,
          'sortDirection': ['asc'],
        },
      ),
      _get(
        'request',
        query: {
          ..._paging,
          'requestedBy': ['2'],
        },
      ),
      for (final filter in ['open', 'resolved', 'all'])
        _get(
          'issue',
          query: {
            ..._paging,
            'filter': [filter],
          },
        ),
      _get(
        'issue',
        query: {
          ..._paging,
          'filter': ['all'],
          'sort': ['modified'],
        },
      ),
      _get('issue/count'),
      _get('issue/4'),
      _post('request', _movie),
      _post('request', {
        'mediaType': 'tv',
        'mediaId': 1100,
        'is4k': true,
        'seasons': [1, 2],
      }),
      _post('request', {..._movie, 'serverId': 0, 'profileId': 4}),
      _post('request', {..._movie, 'serverId': 12}),
      _post('request', {..._movie, 'profileId': 4}),
      _get('service/radarr'),
      _get('service/sonarr'),
      _get('service/radarr/0'),
      _get('service/sonarr/12'),
      _request(HttpMethod.delete, 'api/v1/request/9'),
      _post('request/9/approve'),
      _post('request/9/decline'),
      _post('request/9/retry'),
      _post('issue', {'issueType': 1, 'message': 'a', 'mediaId': 9}),
      _post('issue', {
        'issueType': 1,
        'message': 'a',
        'mediaId': 9,
        'problemSeason': 2,
      }),
      _post('issue', {
        'issueType': 1,
        'message': 'a',
        'mediaId': 9,
        'problemSeason': 2,
        'problemEpisode': 5,
      }),
      _post('issue/4/comment', {'message': 'a'}),
      _post('issue/4/open'),
      _post('issue/4/resolved'),
      _post('auth/local', {'email': 'a@b.test', 'password': 'p'}),
      _post('auth/jellyfin', {'username': 'a', 'password': 'p'}),
      _post('auth/jellyfin/quickconnect/initiate'),
      _get(
        'auth/jellyfin/quickconnect/check',
        query: {
          'secret': [_secret],
        },
      ),
      _post('auth/jellyfin/quickconnect/authenticate', {'secret': _secret}),
      _post('auth/logout'),
    ];
    for (final request in listed) {
      expect(allowList.permits(request), isTrue, reason: request.path);
    }
  });

  test('refuses what changes configuration, users or media', () {
    final unlisted = [
      _get('settings/main'),
      _get(
        'status',
        query: {
          'checkUpdateAvailable': ['true'],
        },
      ),
      _get(
        'status',
        query: {
          'other': ['false'],
        },
      ),
      _get('genres/music'),
      _get('discover/tv/studio/420'),
      _get('discover/movies/network/213'),
      _get('discover/tv/genre/18/extra'),
      _post('genres/tv'),
      _post('discover/tv/genre/18'),
      _get('settings/radarr'),
      _post('settings/main', {'cacheImages': true}),
      _post('settings/network', {'csrfProtection': false}),
      _get('user'),
      _post('user', {'email': 'a@b.test'}),
      _post('user/2/settings/permissions', {'permissions': 2}),
      _post('media/9/available', {'is4k': false}),
      _request(HttpMethod.delete, 'api/v1/media/9'),
      _post('blocklist', {'tmdbId': 1}),
      _request(HttpMethod.put, 'api/v1/request/9', body: _movie),
      _post('request/9/pending'),
      _request(HttpMethod.delete, 'api/v1/issue/4'),
      _request(HttpMethod.delete, 'api/v1/issue/4/comment'),
      _request(HttpMethod.put, 'api/v1/issueComment/4', body: {'message': 'a'}),
      _request(HttpMethod.delete, 'api/v1/issueComment/4'),
      _get('issue', query: _paging),
      _get(
        'issue',
        query: {
          ..._paging,
          'filter': ['bogus'],
        },
      ),
      _get(
        'issue',
        query: {
          ..._paging,
          'filter': ['open', 'resolved'],
        },
      ),
      _get(
        'issue',
        query: {
          ..._paging,
          'filter': ['all'],
          'sort': ['created'],
        },
      ),
      _get(
        'issue',
        query: {
          ..._paging,
          'filter': ['all'],
          'createdBy': ['2'],
        },
      ),
      _get(
        'issue/count',
        query: {
          'filter': ['open'],
        },
      ),
      _post('issue/count'),
      _request(HttpMethod.delete, 'api/v1/issue/count'),
      _post('request', {..._movie, 'userId': 1}),
      _post('request', {..._movie, 'rootFolder': '/x'}),
      _post('request', {
        ..._movie,
        'tags': [1],
      }),
      _post('request', {..._movie, 'languageProfileId': 1}),
      _post('request', {..._movie, 'ServerId': 0}),
      _get('service/sonarr/lookup/1396'),
      _get('service/radarr/lookup/603'),
      _get('service/radarr/0/rootfolders'),
      _get('service/radarr/abc'),
      _get('service/radarr/-1'),
      _get('service/lidarr'),
      _get('service'),
      _get(
        'service/radarr',
        query: {
          'apiKey': ['x'],
        },
      ),
      _post('service/radarr'),
      _post('service/radarr/0'),
      _request(HttpMethod.delete, 'api/v1/service/radarr/0'),
      _post('request', {..._movie, 'ignoreQuota': true}),
      _post('issue', {
        'issueType': 1,
        'message': 'a',
        'mediaId': 9,
        'userId': 1,
      }),
      for (final bad in ['two', '0', '-1', '1.5', '1e3', '', '1234567'])
        _post('issue', {
          'issueType': 1,
          'message': 'a',
          'mediaId': 9,
          'problemSeason': bad,
        }),
      _post('issue', {
        'issueType': 1,
        'message': 'a',
        'mediaId': 9,
        'problemEpisode': 0,
      }),
      _post('issue', {
        'issueType': 1,
        'message': 'a',
        'mediaId': 9,
        'problemSeason': 2,
        'problemEpisode': -3,
      }),
      _post('issue', {
        'issueType': 1,
        'message': 'a',
        'mediaId': 9,
        'problemSeason': [2],
      }),
      _post('issue', {
        'issueType': 1,
        'message': 'a',
        'mediaId': 9,
        'problemseason': 2,
      }),
      _post('issue', {
        'issueType': 1,
        'message': 'a',
        'mediaId': 9,
        'problemSeason': 2,
        'problemEpisode': 5,
        'problemSeries': 1,
      }),
      _post('auth/jellyfin', {
        'username': 'a',
        'password': 'p',
        'hostname': 'x',
      }),
      _post('auth/plex', {'authToken': 't'}),
      _post('auth/reset-password', {'email': 'a@b.test'}),
      _get('auth/jellyfin/quickconnect/check'),
      _get(
        'auth/jellyfin/quickconnect/check',
        query: {
          'secret': ['not hex'],
        },
      ),
      _get(
        'auth/jellyfin/quickconnect/check',
        query: {
          'secret': [_secret],
          'extra': ['1'],
        },
      ),
      _get(
        'auth/jellyfin/quickconnect/check',
        query: {
          'secret': [_secret, _secret],
        },
      ),
      _get('auth/jellyfin/quickconnect/initiate'),
      _get('auth/jellyfin/quickconnect/authenticate'),
      _post('auth/jellyfin/quickconnect/initiate', {'secret': _secret}),
      _post('auth/jellyfin/quickconnect/check'),
      _post('auth/jellyfin/quickconnect/authenticate'),
      _post('auth/jellyfin/quickconnect/authenticate', {'secret': 'not hex'}),
      _post('auth/jellyfin/quickconnect/authenticate', {
        'secret': _secret,
        'hostname': 'x',
      }),
      _post('auth/jellyfin/quickconnect/other'),
      _post('user/2/settings/linked-accounts/jellyfin/quickconnect', {
        'secret': _secret,
      }),
    ];
    for (final request in unlisted) {
      expect(
        allowList.permits(request),
        isFalse,
        reason: '${request.method.name} ${request.path}',
      );
    }
  });

  test('refuses every other read of a title, a person and a collection', () {
    final unlisted = [
      _get('collection'),
      _get('collection/abc'),
      _get('collection/-1'),
      _get('collection/263/extra'),
      _get('collection/263', query: _first),
      _get(
        'collection/263',
        query: {
          'language': ['de'],
        },
      ),
      _get('person'),
      _get('person/abc'),
      _get('person/-1'),
      _get('person/525/images'),
      _get('person/525/combined_credits/extra'),
      _get(
        'person/525',
        query: {
          'language': ['de'],
        },
      ),
      _get(
        'person/525/combined_credits',
        query: {
          'language': ['de'],
        },
      ),
      _get('person/525', query: _first),
      _get(
        'movie/155/similar',
        query: {
          'language': ['de'],
        },
      ),
      _get('movie/155/similar/extra'),
      _get('movie/abc/similar'),
      _get('person/525/similar'),
      _get('collection/263/similar'),
      _get('movie/155/ratings'),
      _get('movie/155/ratingscombined'),
      _get('tv/1396/ratings'),
      _get('discover/movies/language/en'),
      _get('discover/tv/language/en'),
      _get('discover/keyword/1/movies'),
      _get('search/keyword'),
      _get('search/company'),
      _get('discover/watchlist'),
      _get('watchlist'),
      _post('collection/263'),
      _post('person/525'),
      _post('person/525/combined_credits'),
      _post('movie/155/similar'),
      _request(HttpMethod.delete, 'api/v1/collection/263'),
      _request(HttpMethod.put, 'api/v1/person/525'),
      _get('settings/public/extra'),
    ];
    for (final request in unlisted) {
      expect(
        allowList.permits(request),
        isFalse,
        reason: '${request.method.name} ${request.path}',
      );
    }
  });

  test(
    'refuses a destination that is not a plain server or profile number',
    () {
      for (final field in ['serverId', 'profileId']) {
        for (final value in <Object?>[
          -1,
          1.5,
          '',
          'x',
          '1; 2',
          '12345678901',
          true,
          [1],
          {'id': 1},
        ]) {
          expect(
            allowList.permits(_post('request', {..._movie, field: value})),
            isFalse,
            reason: '$field $value',
          );
        }
      }
    },
  );
  test('refuses the user list, one user and every settings route', () {
    final unlisted = [
      _get('user'),
      _get('user/2'),
      _get('user/2/settings/main'),
      _get('user/2/settings/permissions'),
      _get('user/2/settings/password'),
      _get('settings/main'),
      _get('settings/jellyfin'),
      _get('settings/radarr'),
      _post('user', {'email': 'a@b.test'}),
      _request(HttpMethod.put, 'api/v1/user/2/settings/permissions'),
      _request(HttpMethod.put, 'api/v1/user/2'),
      _request(HttpMethod.delete, 'api/v1/user/2'),
      _post('user/2/settings/main', {'username': 'a'}),
      _post('settings/main', {'cacheImages': true}),
    ];
    for (final request in unlisted) {
      expect(
        allowList.permits(request),
        isFalse,
        reason: '${request.method.name} ${request.path}',
      );
    }
    expect(allowList.permits(_get('auth/me')), isTrue);
    expect(allowList.permits(_get('user/2/quota')), isTrue);
    expect(allowList.permits(_get('settings/public')), isTrue);
  });

  test('refuses a request list asked for outside the closed values', () {
    final refused = [
      {
        'filter': ['declined'],
      },
      {
        'filter': ['all'],
      },
      {
        'filter': ['deleted'],
      },
      {
        'filter': ['pending', 'failed'],
      },
      {
        'sort': ['added'],
      },
      {
        'sort': ['requestedBy'],
      },
      {
        'sortDirection': ['desc'],
      },
      {
        'sortDirection': ['sideways'],
      },
      {
        'mediaType': ['music'],
      },
      {
        'mediaType': ['all'],
      },
      {
        'mediaType': ['movie', 'tv'],
      },
      {
        'search': ['a'],
      },
    ];
    for (final extra in refused) {
      expect(
        allowList.permits(_get('request', query: {..._paging, ...extra})),
        isFalse,
        reason: '$extra',
      );
    }
  });

  test('writes nothing but requests and issues', () {
    for (final entry in allowList.entries) {
      switch (entry.requestClass) {
        case RequestClass.read:
          expect(entry.method, HttpMethod.get, reason: entry.path);
        case RequestClass.authentication:
          expect(entry.path, startsWith('api/v1/auth/'));
        case RequestClass.write:
          expect(entry.path, matches(RegExp(r'^api/v1/(request|issue)\b')));
      }
    }
  });
}
