import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'activity_support.dart';
import 'support.dart';

const _otherInstance = 'elsewhere';

ItemRef _series(int id, [String instance = instanceId]) =>
    ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: id);

HistoryControls _controls(ActivityHarness harness) =>
    harness.history as HistoryControls;

Map<String, List<String>> _asked(ActivityHarness harness, String path) =>
    harness.activity.requests
        .singleWhere((request) => request.path == 'api/v3/$path')
        .query;

void main() {
  group('history filters', () {
    test('only Sonarr offers them', () {
      expect(ActivityHarness().history, isA<HistoryControls>());
    });

    test('an empty filter asks for the plain page with the episodes', () async {
      final harness = ActivityHarness();

      final page = await ok(
        _controls(harness).historyFiltered(const HistoryFilter()),
      );

      final query = _asked(harness, 'history');
      expect(query['page'], ['1']);
      expect(query['includeEpisode'], ['true']);
      expect(query['includeSeries'], ['true']);
      expect(query['sortKey'], ['date']);
      expect(query['sortDirection'], ['descending']);
      for (final name in ['eventType', 'seriesIds', 'quality', 'languages']) {
        expect(query, isNot(contains(name)), reason: name);
      }
      expect(page.items, isNotEmpty);
      expect(harness.activity.writes, isEmpty);
    });

    test('offers the six kinds, and shows nothing for retagged', () async {
      final harness = ActivityHarness();

      final page = await ok(
        _controls(harness).historyFiltered(
          const HistoryFilter(eventType: HistoryEventType.retagged),
        ),
      );

      expect(_controls(harness).kinds, historyFilterKinds);
      expect(harness.activity.requests, isEmpty);
      expect(page.items, isEmpty);
      expect(page.hasMore, isFalse);
    });

    const kinds = {
      HistoryEventType.grabbed: '1',
      HistoryEventType.imported: '3',
      HistoryEventType.failed: '4',
      HistoryEventType.deleted: '5',
      HistoryEventType.renamed: '6',
      HistoryEventType.ignored: '7',
    };
    for (final MapEntry(key: type, value: number) in kinds.entries) {
      test('asks the server for ${type.name} as event type $number', () async {
        final harness = ActivityHarness();

        await ok(
          _controls(harness).historyFiltered(HistoryFilter(eventType: type)),
        );

        expect(_asked(harness, 'history')['eventType'], [number]);
      });
    }

    test('asks for the series, qualities and languages together', () async {
      final harness = ActivityHarness();

      await ok(
        _controls(harness).historyFiltered(
          HistoryFilter(
            eventType: HistoryEventType.failed,
            series: {_series(2), _series(1)},
            qualities: const {3, 7},
            languages: const {1},
          ),
          page: 2,
        ),
      );

      final query = _asked(harness, 'history');
      expect(query['page'], ['2']);
      expect(query['eventType'], ['4']);
      expect(query['seriesIds'], unorderedEquals(['1', '2']));
      expect(query['quality'], unorderedEquals(['3', '7']));
      expect(query['languages'], ['1']);
    });

    test('names no series of another service', () async {
      final harness = ActivityHarness();

      await ok(
        _controls(harness).historyFiltered(
          HistoryFilter(series: {_series(2), _series(9, _otherInstance)}),
        ),
      );

      expect(_asked(harness, 'history')['seriesIds'], ['2']);
    });

    test(
      'asks nothing when the chosen series are of another service',
      () async {
        final harness = ActivityHarness();

        final page = await ok(
          _controls(harness).historyFiltered(
            HistoryFilter(series: {_series(9, _otherInstance)}),
          ),
        );

        expect(harness.activity.requests, isEmpty);
        expect(page.items, isEmpty);
        expect(page.hasMore, isFalse);
      },
    );

    test(
      'reads the quality, languages, formats and score of an event',
      () async {
        final harness = ActivityHarness();
        harness.activity.events.add({
          ...harness.activity.events.first,
          'id': 900,
          'customFormats': [
            {'id': 1, 'name': 'x265'},
            {'id': 2, 'name': 'HDR'},
          ],
          'customFormatScore': 120,
          'languages': [
            {'id': 1, 'name': 'English'},
            {'id': 0, 'name': 'Unknown'},
            {'id': 2, 'name': 'French'},
          ],
          'series': {'title': 'The Show'},
        });

        final page = await ok(
          _controls(harness).historyFiltered(const HistoryFilter()),
        );

        final event = page.items.singleWhere((event) => event.id == 900);
        expect(event.quality?.id, 7);
        expect(event.quality?.name, 'Bluray-1080p');
        expect(event.languages, ['English', 'French']);
        expect(event.customFormats, ['x265', 'HDR']);
        expect(event.customFormatScore, 120);
        expect(event.seriesTitle, 'The Show');
        final plain = page.items.singleWhere((event) => event.id == 42);
        expect(plain.quality?.name, 'WEBDL-1080p');
        expect(plain.languages, ['English']);
        expect(plain.customFormats, isEmpty);
        expect(plain.customFormatScore, 0);
        expect(plain.details['message'], isNotEmpty);
      },
    );

    test('lists what the server recorded of a grab', () async {
      final harness = ActivityHarness();

      final page = await ok(
        _controls(harness).historyFiltered(const HistoryFilter()),
      );

      final grab = page.items.firstWhere(
        (event) => event.eventType == HistoryEventType.grabbed,
      );
      expect(grab.details, contains('releaseGroup'));
      expect(grab.details, contains('downloadClientName'));
      final imported = page.items.singleWhere((event) => event.id == 43);
      expect(imported.details['importedPath'], isNotEmpty);
    });
  });

  group('blocklist filters', () {
    test('an empty filter asks for the plain page', () async {
      final harness = ActivityHarness();

      await ok(_controls(harness).blocklistFiltered(const BlocklistFilter()));

      final query = _asked(harness, 'blocklist');
      expect(query['page'], ['1']);
      expect(query, isNot(contains('seriesIds')));
      expect(query, isNot(contains('protocols')));
    });

    test('asks for the series and the one protocol', () async {
      final harness = ActivityHarness();

      await ok(
        _controls(harness).blocklistFiltered(
          BlocklistFilter(
            series: {_series(1), _series(9, _otherInstance)},
            protocols: const {DownloadProtocol.torrent},
          ),
        ),
      );

      final query = _asked(harness, 'blocklist');
      expect(query['seriesIds'], ['1']);
      expect(query['protocols'], ['torrent']);
    });

    test('asks for no protocol when both are chosen', () async {
      final harness = ActivityHarness();

      await ok(
        _controls(harness).blocklistFiltered(
          const BlocklistFilter(
            protocols: {DownloadProtocol.torrent, DownloadProtocol.usenet},
          ),
        ),
      );

      expect(_asked(harness, 'blocklist'), isNot(contains('protocols')));
    });

    test(
      'keeps what matches even when the server ignores the filter',
      () async {
        final harness = ActivityHarness();

        final usenet = await ok(
          _controls(harness).blocklistFiltered(
            const BlocklistFilter(protocols: {DownloadProtocol.usenet}),
          ),
        );
        final other = await ok(
          _controls(harness)
              .blocklistFiltered(BlocklistFilter(series: {_series(77)})),
        );
        final mine = await ok(
          _controls(harness)
              .blocklistFiltered(BlocklistFilter(series: {_series(1)})),
        );

        expect(usenet.items, isEmpty);
        expect(other.items, isEmpty);
        expect(mine.items, hasLength(1));
      },
    );

    test(
      'asks nothing when the chosen series are of another service',
      () async {
        final harness = ActivityHarness();

        final page = await ok(
          _controls(harness).blocklistFiltered(
            BlocklistFilter(series: {_series(1, _otherInstance)}),
          ),
        );

        expect(harness.activity.requests, isEmpty);
        expect(page.items, isEmpty);
      },
    );

    test('reads the protocol, indexer and series of an entry', () async {
      final harness = ActivityHarness();
      harness.activity.blocked.first['indexer'] = 'An indexer';

      final page = await ok(
        _controls(harness).blocklistFiltered(const BlocklistFilter()),
      );

      final entry = page.items.single;
      expect(entry.protocol, DownloadProtocol.torrent);
      expect(entry.indexer, 'An indexer');
      expect(entry.seriesTitle, isNotEmpty);
      expect(entry.itemRef, seriesRef(1));
    });

    test('removes the listed entries in one request', () async {
      final harness = ActivityHarness();

      await ok(harness.history.unblock([3, 1, 2]));

      final request = harness.activity.requests.single;
      expect(request.method, HttpMethod.delete);
      expect(request.path, 'api/v3/blocklist/bulk');
      expect(sentBody(request), {
        'ids': [3, 1, 2],
      });
    });
  });

  group('choices', () {
    test(
      'lists the series, qualities and languages the server knows',
      () async {
        final harness = ActivityHarness();

        final choices = await ok(_controls(harness).choices());

        expect(harness.asked, [
          line(HttpMethod.get, 'qualitydefinition'),
          line(HttpMethod.get, 'language'),
          line(HttpMethod.get, 'series'),
        ]);
        expect(choices.qualities.map((q) => q.id), contains(7));
        expect(choices.languages.map((l) => l.id), everyElement(isNonNegative));
        expect(choices.languages.map((l) => l.name), contains('English'));
        expect(choices.series, isNotEmpty);
        final List<String> names = [
          for (final series in choices.series) series.name,
        ];
        final sorted = List<String>.of(names)
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
        expect(names, orderedEquals(sorted));
        for (final series in choices.series) {
          expect(series.ref.instanceId, instanceId);
          expect(series.ref.kind, MediaKind.series);
        }
        expect(harness.activity.writes, isEmpty);
      },
    );

    test('fails when the server does not answer', () async {
      final harness = ActivityHarness();
      harness.activity.always = FakeSonarr.body('{}', status: 500);

      final failure = await failureOf(_controls(harness).choices());

      expect(failure, isNotNull);
    });
  });
}
