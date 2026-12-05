import 'package:core/core.dart';

import 'support.dart';

FakeServer routes(Map<String, Answer> replies) => FakeServer((request) {
  final method = request.method.name.toUpperCase();
  final path = request.path.replaceFirst('api/v3/', '');
  return replies['$method $path'] ?? const Reply(404, '');
});

Object? sentBody(ServiceRequest request) => (request.body! as JsonBody).value;

Reply refusal(int status, String message) =>
    Reply.json({'message': message}, status: status);

final transportFailures = <String, (Answer, Type)>{
  'an unreachable server': (const NoReply(Unreachable()), Unreachable),
  'a rejected key': (const Reply(401, ''), AuthFailed),
  'a refusal': (const Reply(403, ''), Forbidden),
  'something gone': (const Reply(404, ''), NotFound),
  'a conflict': (const Reply(409, ''), Conflict),
  'rejected values': (const Reply(400, '[]'), Validation),
  'a server error': (refusal(500, 'Example'), ServerError),
  'a login page': (
    const Reply(
      200,
      '<!doctype html><title>Sign in</title>',
      type: 'text/html',
    ),
    ProxyInterception,
  ),
};

final writeFailures = <String, (Answer, Type)>{
  ...transportFailures,
  'an unknown outcome': (const NoReply(OutcomeUnknown()), OutcomeUnknown),
};
