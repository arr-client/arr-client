import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Future<(Harness, Release)> _found([int index = 0]) async {
  final harness = Harness();
  final release = (await succeed(harness.indexers.search('a')))[index];
  harness.server.requests.clear();
  return (harness, release);
}

void main() {
  test('names the release by its guid and indexer alone', () async {
    for (var index = 0; index < 3; index++) {
      final wire = records(fixture('search'))[index];
      final (harness, release) = await _found(index);

      await succeed(harness.indexers.grab(release));

      final request = harness.server.requests.single;
      expect(asked(request), 'POST search');
      expect(request.query, isEmpty);
      expect(sentBody(request), {
        'guid': wire['guid'],
        'indexerId': wire['indexerId'],
      });
    }
  });

  for (final (failure, status, recording) in const [
    (NotFound(), 404, 'grab_expired'),
    (Conflict(), 409, 'grab_indexer_failed'),
    (ServerError(statusCode: 500), 500, 'grab_no_client'),
    (Validation(['invalid']), 400, 'grab_invalid'),
  ]) {
    test('passes on the refusal $status and sends once', () async {
      final (harness, release) = await _found();
      harness.server.routes['POST search'] = failedAnswer(
        failure,
        status: status,
        body: jsonEncode(fixture(recording)),
      );

      expect(await failureOf(harness.indexers.grab(release)), same(failure));
      expect(harness.server.sent, ['POST search']);
    });
  }

  for (final failure in <ServiceFailure>[
    const Unreachable(),
    const AuthFailed(),
    const OutcomeUnknown(),
  ]) {
    test('passes on ${failure.runtimeType} and sends once', () async {
      final (harness, release) = await _found();
      harness.server.routes['POST search'] = failedAnswer(failure);

      expect(await failureOf(harness.indexers.grab(release)), same(failure));
      expect(harness.server.sent, ['POST search']);
    });
  }

  for (final body in ['{"guid":', '[]', '']) {
    test('cannot tell the outcome of the answer "$body"', () async {
      final (harness, release) = await _found();
      harness.server.routes['POST search'] = textAnswer(body);

      expect(
        await failureOf(harness.indexers.grab(release)),
        isA<OutcomeUnknown>(),
      );
      expect(harness.server.sent, ['POST search']);
    });
  }

  group('with a chosen download client', () {
    test('adds its number to the body, and nothing else', () async {
      for (var index = 0; index < 3; index++) {
        final wire = records(fixture('search'))[index];
        final (harness, release) = await _found(index);
        harness.server.routes['POST search'] = jsonAnswer(
          fixture('grab_client'),
        );

        await succeed(harness.indexers.grab(release, downloadClientId: 5));

        final request = harness.server.requests.single;
        expect(asked(request), 'POST search');
        expect(request.query, isEmpty);
        expect(sentBody(request), {
          'guid': wire['guid'],
          'indexerId': wire['indexerId'],
          'downloadClientId': 5,
        });
      }
    });

    test('adds no number when none is chosen', () async {
      final (harness, release) = await _found();

      await succeed(harness.indexers.grab(release));

      expect(
        (sentBody(harness.server.requests.single)! as Map).keys,
        unorderedEquals(['guid', 'indexerId']),
      );
    });

    for (final (recording, status) in const [
      ('grab_client_missing', 500),
      ('grab_client_refused', 500),
    ]) {
      test('passes on the recorded $recording and sends once', () async {
        final (harness, release) = await _found();
        harness.server.routes['POST search'] = failedAnswer(
          const ServerError(statusCode: 500),
          status: status,
          body: jsonEncode(fixture(recording)),
        );

        expect(
          await failureOf(harness.indexers.grab(release, downloadClientId: 99)),
          isA<ServerError>(),
        );
        expect(harness.server.sent, ['POST search']);
      });
    }

    test('does not ask Prowlarr to check the protocol of the client', () async {
      final (harness, release) = await _found();
      harness.server.routes['POST search'] = jsonAnswer(
        fixture('grab_client_mismatch'),
      );

      await succeed(harness.indexers.grab(release, downloadClientId: 7));

      expect(harness.server.sent, ['POST search']);
    });
  });
}
