library;

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';

const _required = ParamRule.any(required: true);

final allowList = AllowList([
  AllowedRequest.read('api/v2/app/version'),
  AllowedRequest.read('api/v2/app/webapiVersion'),
  AllowedRequest.read('api/v2/sync/maindata', query: {'rid': _required}),
  AllowedRequest.read('api/v2/torrents/properties', query: {'hash': _required}),
  AllowedRequest.read('api/v2/torrents/files', query: {'hash': _required}),
  AllowedRequest.read('api/v2/torrents/trackers', query: {'hash': _required}),
  AllowedRequest.authentication(
    HttpMethod.post,
    'api/v2/auth/login',
    body: const BodyRule.form({'username': _required, 'password': _required}),
  ),
]);
