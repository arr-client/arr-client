import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prowlarr/src/models/history_records.dart';

import 'support.dart';

const _all = IndexerHistoryFilter();

Map<String, Object?> _page(
  List<Map<String, Object?>> rows, {
  int pageSize = 50,
  int? total,
}) => {
  'page': 1,
  'pageSize': pageSize,
  'totalRecords': total ?? rows.length,
  'records': rows,
};

void main() {
  group('history', () {
    test(
      'asks for the newest events first, page by page, reading only',
      () async {
        final harness = Harness();

        await succeed(harness.history.page(_all, page: 2));

        final request = harness.server.requests.single;
        expect(asked(request), 'GET history');
        expect(request.body, isNull);
        expect(request.query, {
          'page': ['2'],
          'pageSize': ['50'],
          'sortKey': ['date'],
          'sortDirection': ['descending'],
        });
      },
    );

    test('reads the recorded events in the order the server gave', () async {
      final wire = records((fixture('history')! as Map)['records']);

      final page = await succeed(Harness().history.page(_all));

      expect(page.items.map((event) => event.id), wire.map((r) => r['id']));
      expect(page.items.map((event) => event.kind), [
        IndexerEventKind.query,
        IndexerEventKind.query,
        IndexerEventKind.grabbed,
        IndexerEventKind.query,
      ]);
      final query = page.items.first;
      final data = wire.first['data']! as Map<String, Object?>;
      expect(query.indexerId, wire.first['indexerId']);
      expect(
        query.date.isAtSameMomentAs(DateTime.parse('2026-12-09T11:00:37Z')),
        isTrue,
      );
      expect(query.successful, isTrue);
      expect(query.query, data['query']);
      expect(query.results, 1);
      expect(query.title, isNull);
      final grab = page.items[2];
      final grabData = wire[2]['data']! as Map<String, Object?>;
      expect(grab.title, grabData['grabTitle']);
      expect(grab.client, grabData['downloadClientName']);
      expect(grab.query, isNull);
      expect(grab.results, isNull);
    });

    test('knows whether there are older events', () async {
      final first = await succeed(Harness().history.page(_all));
      expect(first.hasMore, isTrue);
      expect(first.total, 10);

      final harness = Harness()
        ..server.routes['GET history'] = jsonAnswer(
          fixture('history_last_page'),
        );
      final last = await succeed(harness.history.page(_all, page: 3));
      expect(last.hasMore, isFalse);
      expect(last.page, 3);
    });

    test('reads a failure as a failure, and none as none', () async {
      final failed = await succeed(
        (Harness()
              ..server.routes['GET history'] = jsonAnswer(
                fixture('history_failed'),
              ))
            .history
            .page(const IndexerHistoryFilter(failedOnly: true)),
      );
      expect(failed.items.single.successful, isFalse);
      expect(failed.items.single.indexerId, 2);

      final none = await succeed(
        (Harness()
              ..server.routes['GET history'] = jsonAnswer(
                fixture('history_empty'),
              ))
            .history
            .page(_all),
      );
      expect(none.items, isEmpty);
      expect(none.hasMore, isFalse);
    });

    test('sends the filters the server honours', () async {
      final harness = Harness();

      await succeed(
        harness.history.page(
          const IndexerHistoryFilter(
            kind: IndexerEventKind.grabbed,
            indexerIds: {2, 1},
            failedOnly: true,
          ),
        ),
      );

      final query = harness.server.requests.single.query;
      expect(query['eventType'], ['1']);
      expect(query['successful'], ['false']);
      expect(query['indexerIds'], ['2', '1']);
    });

    for (final kind in IndexerEventKind.filterable) {
      test('asks for ${kind.wire} by its number', () async {
        final harness = Harness();

        await succeed(harness.history.page(IndexerHistoryFilter(kind: kind)));

        expect(harness.server.requests.single.query['eventType'], [
          '${kind.code}',
        ]);
      });
    }

    test('sends no filter that is not chosen', () async {
      final harness = Harness();

      await succeed(harness.history.page(_all));
      await succeed(
        harness.history.page(
          const IndexerHistoryFilter(kind: IndexerEventKind.unknown),
        ),
      );

      for (final request in harness.server.requests) {
        expect(
          request.query.keys,
          isNot(anyOf(contains('eventType'), contains('successful'))),
        );
        expect(request.query.keys, isNot(contains('indexerIds')));
      }
    });

    test('keeps the raw name of an event kind it does not know', () async {
      final row = records((fixture('history')! as Map)['records']).first
        ..['eventType'] = 'indexerTeleport';
      final harness = Harness()
        ..server.routes['GET history'] = jsonAnswer(_page([row]));

      final event = (await succeed(harness.history.page(_all))).items.single;

      expect(event.kind, IndexerEventKind.unknown);
      expect(event.rawKind, 'indexerTeleport');
    });

    test('copes with an event without data or an indexer', () async {
      final harness = Harness()
        ..server.routes['GET history'] = jsonAnswer(
          _page([
            {
              'id': 7,
              'date': '2026-12-09T11:00:37Z',
              'successful': true,
              'eventType': 'indexerRss',
            },
          ]),
        );

      final event = (await succeed(harness.history.page(_all))).items.single;

      expect(event.kind, IndexerEventKind.rss);
      expect(event.indexerId, isNull);
      expect(event.query, isNull);
      expect(event.results, isNull);
    });

    test('keeps no address, host or key of the server', () async {
      final page = await succeed(Harness().history.page(_all));

      final text = [
        for (final event in page.items)
          [event.query, event.title, event.client, event.rawKind].join(' '),
      ].join(' ');
      expect(text, isNot(contains('redacted.invalid')));
      expect(text, isNot(contains('http')));
    });

    test('passes on a failure, asking once', () async {
      const failure = ServerError(statusCode: 500);
      final harness = Harness()
        ..server.routes['GET history'] = failedAnswer(failure, status: 500);

      expect(await failureOf(harness.history.page(_all)), same(failure));
      expect(harness.server.requests, hasLength(1));
    });

    test('cannot understand an answer that is no page', () async {
      for (final body in [
        <Object>[],
        <String, Object?>{},
        _page([], pageSize: 0),
        {'pageSize': 50, 'totalRecords': 1, 'records': 'x'},
      ]) {
        final harness = Harness()
          ..server.routes['GET history'] = jsonAnswer(body);

        expect(
          await failureOf(harness.history.page(_all)),
          isA<MalformedResponse>(),
        );
      }
    });

    for (final field in ['id', 'date']) {
      test('cannot understand an event without its $field', () async {
        final row = records((fixture('history')! as Map)['records']).first
          ..remove(field);
        final harness = Harness()
          ..server.routes['GET history'] = jsonAnswer(_page([row]));

        expect(
          await failureOf(harness.history.page(_all)),
          isA<MalformedResponse>(),
        );
      });
    }
  });
}
