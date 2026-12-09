import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Future<(Harness, List<Release>)> _found() async {
  final harness = Harness();
  harness.server.routes['GET search'] = jsonAnswer(fixture('search_mixed'));
  final releases = await succeed(harness.indexers.search('a'));
  harness.server.requests.clear();
  return (harness, releases);
}

Map<String, Object?> _wire(Release release) => {
  'guid': release.guid,
  'indexerId': release.indexerId,
};

void main() {
  test('sends the guid and indexer of each result and nothing else', () async {
    final (harness, releases) = await _found();
    harness.server.routes['POST search/bulk'] = jsonAnswer(fixture('bulk_two'));

    final grabbed = await succeed(
      harness.indexers.grabMany([releases[0], releases[2]]),
    );

    final request = harness.server.requests.single;
    expect(asked(request), 'POST search/bulk');
    expect(request.query, isEmpty);
    expect(sentBody(request), [_wire(releases[0]), _wire(releases[2])]);
    expect(grabbed, {releases[0].key, releases[2].key});
  });

  test('says which results Prowlarr grabbed when it grabbed some', () async {
    final (harness, releases) = await _found();
    harness.server.routes['POST search/bulk'] = jsonAnswer(
      fixture('bulk_partial'),
    );

    final grabbed = await succeed(
      harness.indexers.grabMany([releases[0], releases[3]]),
    );

    expect(grabbed, {releases[3].key});
    expect(harness.server.sent, ['POST search/bulk']);
  });

  test('ignores a grabbed result it did not send', () async {
    final (harness, releases) = await _found();
    harness.server.routes['POST search/bulk'] = jsonAnswer(fixture('bulk_two'));

    final grabbed = await succeed(harness.indexers.grabMany([releases[0]]));

    expect(grabbed, {releases[0].key});
  });

  for (final (failure, status, recording) in const [
    (Validation(['redacted']), 400, 'bulk_refused'),
    (NotFound(), 404, 'bulk_indexer_missing'),
    (ServerError(statusCode: 500), 500, 'grab_client_missing'),
  ]) {
    test('passes on the refusal $status and sends once', () async {
      final (harness, releases) = await _found();
      harness.server.routes['POST search/bulk'] = failedAnswer(
        failure,
        status: status,
        body: jsonEncode(fixture(recording)),
      );

      expect(
        await failureOf(harness.indexers.grabMany([releases[0]])),
        same(failure),
      );
      expect(harness.server.sent, ['POST search/bulk']);
    });
  }

  for (final failure in <ServiceFailure>[
    const Unreachable(),
    const AuthFailed(),
    const OutcomeUnknown(),
  ]) {
    test('passes on ${failure.runtimeType} and sends once', () async {
      final (harness, releases) = await _found();
      harness.server.routes['POST search/bulk'] = failedAnswer(failure);

      expect(
        await failureOf(harness.indexers.grabMany([releases[0]])),
        same(failure),
      );
      expect(harness.server.sent, ['POST search/bulk']);
    });
  }

  for (final body in ['{"guid":', '{}', '"ok"', '']) {
    test('cannot tell the outcome of the answer "$body"', () async {
      final (harness, releases) = await _found();
      harness.server.routes['POST search/bulk'] = textAnswer(body);

      expect(
        await failureOf(harness.indexers.grabMany([releases[0]])),
        isA<OutcomeUnknown>(),
      );
      expect(harness.server.sent, ['POST search/bulk']);
    });
  }

  test('sends nothing for no result or for a result twice', () async {
    final (harness, releases) = await _found();

    expect(await failureOf(harness.indexers.grabMany([])), isA<Validation>());
    expect(
      await failureOf(harness.indexers.grabMany([releases[0], releases[0]])),
      isA<Validation>(),
    );

    expect(harness.server.requests, isEmpty);
  });
}
