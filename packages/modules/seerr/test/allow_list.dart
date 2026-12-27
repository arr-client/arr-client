library;

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';

const _any = ParamRule.any();
const _required = ParamRule.any(required: true);
const _text = ParamRule.nonEmpty();
const _number = ParamRule.matching(_isPositiveNumber, required: false);
const _paging = {'take': _required, 'skip': _required};
const _page = {'page': _any};

AllowedRequest _read(String path, {Map<String, ParamRule> query = const {}}) =>
    AllowedRequest.read('api/v1/$path', query: query);

AllowedRequest _write(
  String path, {
  HttpMethod method = HttpMethod.post,
  BodyRule body = const BodyRule.none(),
}) => AllowedRequest.write(method, 'api/v1/$path', body: body);

AllowedRequest _auth(String path, {BodyRule body = const BodyRule.none()}) =>
    AllowedRequest.authentication(HttpMethod.post, 'api/v1/$path', body: body);

final _hexSecret = RegExp(r'^[A-Fa-f0-9]{8,128}$');

const _quickConnectSecret = ParamRule.matching(_isHexSecret);

final _serviceId = RegExp(r'^\d{1,9}$');

const _destinationId = ParamRule.matching(_isServiceId, required: false);

bool _isServiceId(String value) => _serviceId.hasMatch(value);

bool _isHexSecret(String value) => _hexSecret.hasMatch(value);

final _positiveNumber = RegExp(r'^[1-9][0-9]{0,5}$');

bool _isPositiveNumber(String value) => _positiveNumber.hasMatch(value);

final _day = RegExp(r'^\d{4}-\d{2}-\d{2}$');

bool _isDay(String value) => _day.hasMatch(value);

final allowList = AllowList([
  AllowedRequest.read('imageproxy/**'),
  _read('auth/me'),
  _read(
    'status',
    query: {
      'checkUpdateAvailable': ParamRule.only({'false'}, required: false),
    },
  ),
  _read('settings/public'),
  _read('search', query: {'query': _text, ..._page}),
  _read('discover/trending', query: _page),
  _read(
    'discover/{movies|tv}',
    query: {
      ..._page,
      'sortBy': ParamRule.only({
        'vote_average.desc',
        'primary_release_date.desc',
        'first_air_date.desc',
      }, required: false),
      'voteCountGte': ParamRule.matching(_isPositiveNumber, required: false),
      'primaryReleaseDateGte': ParamRule.matching(_isDay, required: false),
      'primaryReleaseDateLte': ParamRule.matching(_isDay, required: false),
      'firstAirDateGte': ParamRule.matching(_isDay, required: false),
      'firstAirDateLte': ParamRule.matching(_isDay, required: false),
    },
  ),
  _read('discover/{movies|tv}/upcoming', query: _page),
  _read('genres/{movie|tv}'),
  _read('discover/{movies|tv}/genre/{id}', query: _page),
  _read('discover/tv/network/{id}', query: _page),
  _read('discover/movies/studio/{id}', query: _page),
  _read('movie/{id}'),
  _read('tv/{id}'),
  _read('tv/{id}/season/{n}'),
  _read('{movie|tv}/{id}/recommendations', query: _page),
  _read('{movie|tv}/{id}/similar', query: _page),
  _read('collection/{id}'),
  _read('person/{id}'),
  _read('person/{id}/combined_credits'),
  _read('user/{id}/quota'),
  _read('service/{radarr|sonarr}'),
  _read('service/{radarr|sonarr}/{id}'),
  _read(
    'request',
    query: {
      ..._paging,
      'filter': ParamRule.only({
        'pending',
        'approved',
        'processing',
        'completed',
        'available',
        'failed',
      }, required: false),
      'sort': ParamRule.only({'modified'}, required: false),
      'sortDirection': ParamRule.only({'asc'}, required: false),
      'mediaType': ParamRule.only({'movie', 'tv'}, required: false),
      'requestedBy': _any,
    },
  ),
  _read('request/count'),
  _read(
    'issue',
    query: {
      ..._paging,
      'filter': ParamRule.only({'open', 'resolved', 'all'}),
      'sort': ParamRule.only({'modified'}, required: false),
    },
  ),
  _read('issue/count'),
  _read('issue/{id}'),
  _write(
    'request',
    body: const BodyRule.jsonObject({
      'mediaType': ParamRule.only({'movie', 'tv'}),
      'mediaId': _required,
      'is4k': ParamRule.only({'true', 'false'}),
      'seasons': _any,
      'tvdbId': _any,
      'serverId': _destinationId,
      'profileId': _destinationId,
    }, closed: true),
  ),
  _write('request/{id}', method: HttpMethod.delete),
  _write('request/{id}/{approve|decline}'),
  _write('request/{id}/retry'),
  _write(
    'issue',
    body: const BodyRule.jsonObject({
      'issueType': ParamRule.only({'1', '2', '3', '4'}),
      'message': _text,
      'mediaId': _required,
      'problemSeason': _number,
      'problemEpisode': _number,
    }, closed: true),
  ),
  _write(
    'issue/{id}/comment',
    body: const BodyRule.jsonObject({'message': _text}, closed: true),
  ),
  _write('issue/{id}/{open|resolved}'),
  _auth(
    'auth/local',
    body: const BodyRule.jsonObject({
      'email': _text,
      'password': _text,
    }, closed: true),
  ),
  _auth(
    'auth/jellyfin',
    body: const BodyRule.jsonObject({
      'username': _text,
      'password': _text,
    }, closed: true),
  ),
  _read(
    'auth/jellyfin/quickconnect/check',
    query: {'secret': _quickConnectSecret},
  ),
  _auth('auth/jellyfin/quickconnect/initiate'),
  _auth(
    'auth/jellyfin/quickconnect/authenticate',
    body: const BodyRule.jsonObject({
      'secret': _quickConnectSecret,
    }, closed: true),
  ),
  _auth('auth/logout'),
]);
