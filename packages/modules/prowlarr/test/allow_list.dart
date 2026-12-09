library;

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';

const _any = ParamRule.any();

final allowList = AllowList([
  for (final path in [
    'system/status',
    'health',
    'indexer',
    'indexer/categories',
    'indexerstatus',
  ])
    AllowedRequest.read('api/v1/$path'),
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
    },
  ),
  AllowedRequest.write(
    HttpMethod.post,
    'api/v1/search',
    body: const BodyRule.jsonObject({
      'guid': ParamRule.nonEmpty(),
      'indexerId': ParamRule.nonEmpty(),
    }, closed: true),
  ),
]);
