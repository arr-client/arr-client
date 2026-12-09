import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

IndexerStatistics _statistics(Harness harness) {
  final provider = harness.indexers;
  if (provider is! IndexerStatistics) {
    fail('The indexer search of Prowlarr does not offer statistics');
  }
  return provider;
}

final _from = DateTime.utc(2026, 11, 9);
final _to = DateTime.utc(2026, 12, 10);

void main() {
  group('indexer statistics', () {
    test(
      'reads the period as a start and an end date, and nothing else',
      () async {
        final harness = Harness();
        harness.server.routes['GET indexerstats'] = jsonAnswer(
          fixture('indexerstats'),
        );

        await succeed(
          _statistics(harness).indexerStatistics(from: _from, to: _to),
        );

        final request = harness.server.requests.single;
        expect(asked(request), 'GET indexerstats');
        expect(request.query, {
          'startDate': ['2026-11-09T00:00:00.000Z'],
          'endDate': ['2026-12-10T00:00:00.000Z'],
        });
        expect(request.body, isNull);
      },
    );

    test('sends a local time as the moment it is, in UTC', () async {
      final harness = Harness();
      harness.server.routes['GET indexerstats'] = jsonAnswer(
        fixture('indexerstats'),
      );

      await succeed(
        _statistics(harness).indexerStatistics(
          from: DateTime.parse('2026-11-09T00:00:00+03:00'),
          to: DateTime.parse('2026-12-10T00:00:00+03:00'),
        ),
      );

      expect(harness.server.requests.single.query, {
        'startDate': ['2026-11-08T21:00:00.000Z'],
        'endDate': ['2026-12-09T21:00:00.000Z'],
      });
    });

    test('reads what the server recorded for each indexer', () async {
      final harness = Harness();
      final wire = fixture('indexerstats')! as Map<String, Object?>;
      harness.server.routes['GET indexerstats'] = jsonAnswer(wire);
      final recorded = records(wire['indexers']);
      expect(recorded, hasLength(3));

      final found = await succeed(
        _statistics(harness).indexerStatistics(from: _from, to: _to),
      );

      expect(found.map((stat) => stat.id), recorded.map((r) => r['indexerId']));
      expect(
        found.map((stat) => stat.name),
        recorded.map((r) => r['indexerName']),
      );
      expect(
        found.map((stat) => stat.queries),
        recorded.map((r) => r['numberOfQueries']),
      );
      expect(
        found.map((stat) => stat.grabs),
        recorded.map((r) => r['numberOfGrabs']),
      );
      expect(
        found.map((stat) => stat.failedQueries),
        recorded.map((r) => r['numberOfFailedQueries']),
      );
      expect(
        found.map((stat) => stat.failedGrabs),
        recorded.map((r) => r['numberOfFailedGrabs']),
      );
      expect(
        found.map((stat) => stat.averageResponseMs),
        recorded.map((r) => r['averageResponseTime']),
      );
      expect(found.map((stat) => stat.failedQueries), [0, 1, 0]);
      expect(found.map((stat) => stat.averageResponseMs), [1, 1, 2501]);
    });

    test(
      'reads a failed query as one of the queries, not beside them',
      () async {
        final harness = Harness();
        harness.server.routes['GET indexerstats'] = jsonAnswer(
          fixture('indexerstats'),
        );

        final found = await succeed(
          _statistics(harness).indexerStatistics(from: _from, to: _to),
        );

        final failing = found.singleWhere((stat) => stat.failedQueries > 0);
        expect(failing.queries, 4);
        expect(failing.failedQueries, 1);
        expect(failing.failures, 1);
      },
    );

    test('lists none for a period without use', () async {
      final harness = Harness();
      harness.server.routes['GET indexerstats'] = jsonAnswer(
        fixture('indexerstats_empty'),
      );

      expect(
        await succeed(
          _statistics(harness).indexerStatistics(from: _from, to: _to),
        ),
        isEmpty,
      );
    });

    test('reads a record without counts as no use', () async {
      final harness = Harness();
      harness.server.routes['GET indexerstats'] = jsonAnswer({
        'indexers': [
          {'indexerId': 7, 'indexerName': 'Bare'},
        ],
      });

      final found = await succeed(
        _statistics(harness).indexerStatistics(from: _from, to: _to),
      );

      expect(found.single.queries, 0);
      expect(found.single.averageResponseMs, 0);
    });

    test('passes on a failure, asking once', () async {
      const failure = ServerError(statusCode: 500);
      final harness = Harness();
      harness.server.routes['GET indexerstats'] = failedAnswer(
        failure,
        status: 500,
      );

      expect(
        await failureOf(
          _statistics(harness).indexerStatistics(from: _from, to: _to),
        ),
        same(failure),
      );
      expect(harness.server.requests, hasLength(1));
    });

    for (final (name, body) in <(String, Object?)>[
      ('a list', <Object?>[]),
      (
        'an indexer without its id',
        {
          'indexers': [
            {'indexerName': 'x'},
          ],
        },
      ),
      (
        'an indexer without its name',
        {
          'indexers': [
            {'indexerId': 1},
          ],
        },
      ),
      (
        'a count that is text',
        {
          'indexers': [
            {'indexerId': 1, 'indexerName': 'x', 'numberOfQueries': 'many'},
          ],
        },
      ),
      (
        'a count below zero',
        {
          'indexers': [
            {'indexerId': 1, 'indexerName': 'x', 'numberOfQueries': -1},
          ],
        },
      ),
      ('indexers that are no list', {'indexers': 'none'}),
    ]) {
      test('cannot understand $name', () async {
        final harness = Harness();
        harness.server.routes['GET indexerstats'] = jsonAnswer(body);

        expect(
          await failureOf(
            _statistics(harness).indexerStatistics(from: _from, to: _to),
          ),
          isA<MalformedResponse>(),
        );
      });
    }

    test('points at the indexers list of one indexer', () {
      final route = _statistics(Harness()).indexerRoute(7);

      expect(route.instanceId, instanceId);
      expect(route.path, 'prowlarr/search');
      expect(route.query, {'indexer': '7'});
      expect(
        route.location,
        '/instances/$instanceId/prowlarr/search?indexer=7',
      );
    });

    test('is one read: no other path, no write', () async {
      final harness = Harness();
      harness.server.routes['GET indexerstats'] = jsonAnswer(
        fixture('indexerstats'),
      );

      await succeed(
        _statistics(harness).indexerStatistics(from: _from, to: _to),
      );

      expect(harness.server.sent, ['GET indexerstats']);
    });
  });
}
