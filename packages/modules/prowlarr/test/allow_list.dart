library;

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';

const _any = ParamRule.any();

final allowList = AllowList([
  for (final path in [
    'system/status',
    'system/task',
    'update',
    'command',
    'health',
    'indexer',
    'indexer/categories',
    'indexerstatus',
    'applications',
    'downloadclient',
    'tag/detail',
  ])
    AllowedRequest.read('api/v1/$path'),
  AllowedRequest.read(
    'api/v1/indexerstats',
    query: {
      'startDate': const ParamRule.nonEmpty(),
      'endDate': const ParamRule.nonEmpty(),
    },
  ),
  AllowedRequest.read(
    'api/v1/search',
    query: {
      'query': const ParamRule.nonEmpty(),
      'type': const ParamRule.only({
        'search',
        'movie',
        'tv',
        'audio',
        'book',
      }, required: false),
      'categories': _any,
      'indexerIds': _any,
      'limit': const ParamRule.only({'100'}, required: false),
      'offset': ParamRule.only({
        for (var page = 1; page <= 100; page++) '${page * 100}',
      }, required: false),
    },
  ),
  AllowedRequest.read(
    'api/v1/log',
    query: {
      'page': _any,
      'pageSize': _any,
      'sortKey': const ParamRule.only({'time'}),
      'sortDirection': const ParamRule.only({'descending'}),
      'level': const ParamRule.only({'info', 'warn', 'error'}, required: false),
    },
  ),
  AllowedRequest.read(
    'api/v1/history',
    query: {
      'page': _any,
      'pageSize': _any,
      'sortKey': const ParamRule.only({'date'}),
      'sortDirection': const ParamRule.only({'descending'}),
      'eventType': const ParamRule.only({
        '1',
        '2',
        '3',
        '4',
        '5',
      }, required: false),
      'successful': const ParamRule.only({'false'}, required: false),
      'indexerIds': _any,
    },
  ),
  AllowedRequest.write(
    HttpMethod.post,
    'api/v1/search',
    body: const BodyRule.jsonObject({
      'guid': ParamRule.nonEmpty(),
      'indexerId': ParamRule.nonEmpty(),
      'downloadClientId': ParamRule.any(),
    }, closed: true),
  ),
  AllowedRequest.write(
    HttpMethod.post,
    'api/v1/search/bulk',
    body: const BodyRule.jsonObjects({
      'guid': ParamRule.nonEmpty(),
      'indexerId': ParamRule.nonEmpty(),
    }, closed: true),
  ),
]);
