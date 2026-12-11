library;

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';

const _required = ParamRule.any(required: true);

final allowList = AllowList([
  AllowedRequest.read('api/v2/app/version'),
  AllowedRequest.read('api/v2/app/webapiVersion'),
  AllowedRequest.read('api/v2/app/buildInfo'),
  AllowedRequest.read(
    'api/v2/log/main',
    query: {
      'normal': ParamRule.only({'true'}),
      'info': ParamRule.only({'true'}),
      'warning': ParamRule.only({'true'}),
      'critical': ParamRule.only({'true'}),
      'last_known_id': _required,
    },
  ),
  AllowedRequest.read('api/v2/sync/maindata', query: {'rid': _required}),
  AllowedRequest.authentication(
    HttpMethod.post,
    'api/v2/auth/login',
    body: const BodyRule.form({'username': _required, 'password': _required}),
  ),
]);
