import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servarr/servarr.dart';

import 'support.dart';

typedef _Read = ServiceResult<Object?> Function(ServarrClient client);

final _reads = <String, _Read>{
  'status': (client) => client.status(),
  'options': (client) => client.options(),
  'queue': (client) => client.queue(),
  'history': (client) => client.history(),
  'commandStatus': (client) => client.commandStatus(77),
  'health': (client) => client.health(),
};

void main() {
  for (final service in services) {
    group('${service.name} system status', () {
      test('reads the application name and version', () async {
        final server = FakeServer.paths({
          'system/status': service.fixture('system_status'),
        });

        final status = await value(service.client(server).status());

        expect(status.appName, service.name);
        expect(status.version, service.version);
        final request = server.requests.single;
        expect(request.method, HttpMethod.get);
        expect(request.path, 'api/v3/system/status');
        expect(request.query, isEmpty);
        expect(request.body, isNull);
      });

      for (final field in ['appName', 'version']) {
        test('cannot understand a status without $field', () async {
          final body = service.object('system_status')..remove(field);
          final server = FakeServer.paths({'system/status': body});

          expect(
            await failure(service.client(server).status()),
            isA<MalformedResponse>(),
          );
        });
      }
    });
  }

  group('every read', () {
    final failures = <String, (Answer, Matcher)>{
      'an unreachable server': (
        const NoReply(Unreachable()),
        isA<Unreachable>(),
      ),
      'a rejected key': (const Reply(401, ''), isA<AuthFailed>()),
      'a server error': (
        Reply.json({'message': 'Example'}, status: 500),
        isA<ServerError>().having((f) => f.statusCode, 'statusCode', 500),
      ),
      'a login page': (
        const Reply(
          200,
          '<!doctype html><title>Sign in</title>',
          type: 'text/html',
        ),
        isA<ProxyInterception>(),
      ),
      'JSON that breaks off': (
        const Reply(200, '[{"id":'),
        isA<MalformedResponse>(),
      ),
      'JSON of another shape': (
        const Reply(200, '"ok"'),
        isA<MalformedResponse>(),
      ),
    };

    for (final MapEntry(key: name, value: read) in _reads.entries) {
      for (final MapEntry(key: cause, value: (answer, expected))
          in failures.entries) {
        test('$name reports $cause', () async {
          final server = FakeServer.always(answer);

          expect(await failure(read(radarr.client(server))), expected);

          final paths = server.requests.map((request) => request.path);
          expect(paths.toSet(), hasLength(paths.length));
        });
      }
    }
  });
}
