import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';
import 'support.dart';

const _numbers = {
  HistoryEventType.grabbed: 1,
  HistoryEventType.imported: 3,
  HistoryEventType.failed: 4,
  HistoryEventType.deleted: 5,
  HistoryEventType.renamed: 6,
  HistoryEventType.retagged: 9,
  HistoryEventType.ignored: 10,
};

HistoryControls _controls(Harness harness) =>
    harness.history as HistoryControls;

Map<String, List<String>> _query(Harness harness) => harness.server.requests
    .singleWhere((request) => request.path == 'api/v1/history')
    .query;

Future<List<int>> _ids(
  Harness harness,
  HistoryFilter filter, {
  int page = 1,
}) async => [
  for (final event in (await ok(
    _controls(harness).historyFiltered(filter, page: page),
  )).items)
    event.id,
];

void main() {
  test('offers the seven kinds of event Lidarr writes, in order', () {
    expect(_controls(Harness()).kinds, _numbers.keys.toList());
  });

  group('history', () {
    for (final MapEntry(key: type, value: number) in _numbers.entries) {
      test('asks for ${type.name} as event $number', () async {
        final harness = Harness();

        await _ids(harness, HistoryFilter(eventType: type));

        final query = _query(harness);
        expect(query['eventType'], ['$number']);
        expect(query.containsKey('quality'), isFalse);
        expect(query['includeArtist'], ['true']);
        expect(query['includeAlbum'], ['true']);
        expect(query['page'], ['1']);
      });
    }

    for (final (type, word) in [
      (HistoryEventType.grabbed, 'grabbed'),
      (HistoryEventType.imported, 'trackFileImported'),
      (HistoryEventType.failed, 'downloadFailed'),
      (HistoryEventType.deleted, 'trackFileDeleted'),
    ]) {
      test('lists only the events of the server that are $word', () async {
        final harness = Harness();

        final shown = await _ids(harness, HistoryFilter(eventType: type));

        expect(shown, [
          for (final r in pageRecords('activity_history'))
            if (r['eventType'] == word) r['id']! as int,
        ]);
        expect(shown, isNotEmpty);
      });
    }

    test('asks for one quality', () async {
      final harness = Harness();

      final shown = await _ids(harness, const HistoryFilter(qualities: {6}));

      expect(_query(harness)['quality'], ['6']);
      expect(_query(harness).containsKey('eventType'), isFalse);
      expect(shown, [
        for (final r in pageRecords('activity_history'))
          if (((r['quality']! as Map)['quality']! as Map)['id'] == 6)
            r['id']! as int,
      ]);
    });

    test('adds several qualities up and keeps the kind', () async {
      final harness = Harness();

      await _ids(
        harness,
        const HistoryFilter(
          eventType: HistoryEventType.grabbed,
          qualities: {1, 4},
        ),
      );

      expect(_query(harness)['quality'], unorderedEquals(['1', '4']));
      expect(_query(harness)['eventType'], ['1']);
    });

    test('asks for the page it is given', () async {
      final harness = Harness();

      await _ids(
        harness,
        const HistoryFilter(eventType: HistoryEventType.grabbed),
        page: 2,
      );

      expect(_query(harness)['page'], ['2']);
    });

    test('sends no date range', () async {
      final harness = Harness();

      await _ids(
        harness,
        const HistoryFilter(eventType: HistoryEventType.failed, qualities: {4}),
      );

      expect(_query(harness).keys.toSet(), {
        'page',
        'pageSize',
        'sortKey',
        'sortDirection',
        'includeArtist',
        'includeAlbum',
        'eventType',
        'quality',
      });
    });

    for (final (name, filter) in <(String, HistoryFilter)>[
      (
        'an artist',
        HistoryFilter(
          series: {
            ItemRef(
              instanceId: instanceId,
              kind: MediaKind.artist,
              remoteId: 1,
            ),
          },
        ),
      ),
      ('a language', const HistoryFilter(languages: {1})),
      (
        'a kind Lidarr never writes',
        const HistoryFilter(eventType: HistoryEventType.other),
      ),
    ]) {
      test('shows nothing, and asks nothing, for $name', () async {
        final harness = Harness();

        final page = await ok(_controls(harness).historyFiltered(filter));

        expect(page.items, isEmpty);
        expect(page.hasMore, isFalse);
        expect(harness.server.requests, isEmpty);
      });
    }

    test('reads a retagged file as retagged', () async {
      final harness = Harness();
      harness.server.history.first['eventType'] = 'trackFileRetagged';
      final id = harness.server.history.first['id']! as int;

      final page = await ok(harness.history.history());

      expect(
        page.items.singleWhere((event) => event.id == id).eventType,
        HistoryEventType.retagged,
      );
    });
  });

  group('the choices', () {
    test('are the qualities of the server, and nothing else', () async {
      final harness = Harness();

      final choices = await ok(_controls(harness).choices());

      expect(harness.asked, [line(HttpMethod.get, 'qualitydefinition')]);
      expect(choices.languages, isEmpty);
      expect(choices.series, isEmpty);
      expect(choices.qualities, isNotEmpty);
      expect(
        choices.qualities.map((quality) => quality.name),
        containsAll(['MP3-320', 'FLAC']),
      );
      final flac = choices.qualities.singleWhere((q) => q.name == 'FLAC');
      expect(flac.id, 6);
    });

    test('fail when the server does', () async {
      final harness = Harness();
      harness.server.overrides['qualitydefinition'] = FakeLidarr.body(
        '',
        status: 500,
      );

      expect(await failureOf(_controls(harness).choices()), isA<ServerError>());
    });
  });

  group('blocklist', () {
    test('asks the server for nothing but a page', () async {
      final harness = Harness();

      await ok(
        _controls(harness).blocklistFiltered(
          const BlocklistFilter(protocols: {DownloadProtocol.torrent}),
        ),
      );

      final request = harness.server.requests.single;
      expect(request.path, 'api/v1/blocklist');
      expect(request.query.keys.toSet(), {
        'page',
        'pageSize',
        'sortKey',
        'sortDirection',
      });
    });

    test('keeps the entries of the protocol chosen', () async {
      expect(
        pageRecords('activity_blocklist').single['protocol'],
        'TorrentDownloadProtocol',
      );
      const recorded = DownloadProtocol.torrent;

      final kept = await ok(
        _controls(Harness())
            .blocklistFiltered(const BlocklistFilter(protocols: {recorded})),
      );
      final other = await ok(
        _controls(Harness()).blocklistFiltered(
          BlocklistFilter(protocols: {DownloadProtocol.usenet}),
        ),
      );

      expect(kept.items, hasLength(1));
      expect(other.items, isEmpty);
    });

    test('keeps everything when both protocols are chosen', () async {
      final page = await ok(
        _controls(Harness()).blocklistFiltered(
          const BlocklistFilter(
            protocols: {DownloadProtocol.torrent, DownloadProtocol.usenet},
          ),
        ),
      );

      expect(page.items, hasLength(1));
    });

    test('does not claim the total of the unfiltered list', () async {
      final harness = Harness();

      final page = await ok(
        _controls(harness).blocklistFiltered(
          const BlocklistFilter(protocols: {DownloadProtocol.usenet}),
        ),
      );
      final plain = await ok(harness.history.blocklist());

      expect(page.items, isEmpty);
      expect(page.total, isNull);
      expect(plain.total, isNotNull);
    });

    test('keeps whether there are more pages', () async {
      final harness = Harness();
      harness.server.blocklist
        ..clear()
        ..addAll(
          List.generate(
            60,
            (index) => {
              ...pageRecords('activity_blocklist').single,
              'id': index + 1,
            },
          ),
        );

      final page = await ok(
        _controls(harness).blocklistFiltered(
          const BlocklistFilter(protocols: {DownloadProtocol.usenet}),
        ),
      );

      expect(page.items, isEmpty);
      expect(page.hasMore, isTrue);
    });

    test('shows nothing, and asks nothing, for an artist', () async {
      final harness = Harness();

      final page = await ok(
        _controls(harness).blocklistFiltered(
          BlocklistFilter(
            series: {
              ItemRef(
                instanceId: instanceId,
                kind: MediaKind.artist,
                remoteId: 1,
              ),
            },
          ),
        ),
      );

      expect(page.items, isEmpty);
      expect(harness.server.requests, isEmpty);
    });
  });

  group('the allow list', () {
    ServiceRequest history(Map<String, List<String>> query) =>
        ServiceRequest(HttpMethod.get, 'api/v1/history', query: query);

    for (final number in _numbers.values) {
      test('permits event $number', () {
        expect(
          allowList.permits(
            history({
              'eventType': ['$number'],
              'quality': ['6'],
            }),
          ),
          isTrue,
        );
      });
    }

    for (final number in ['0', '2', '7', '8', '11', 'grabbed']) {
      test('refuses event $number, which no filter sends', () {
        expect(
          allowList.permits(
            history({
              'eventType': [number],
            }),
          ),
          isFalse,
        );
      });
    }

    test('refuses a date range, which the server ignores', () {
      expect(
        allowList.permits(
          history({
            'startDate': ['2026-12-01'],
          }),
        ),
        isFalse,
      );
    });

    test('refuses a protocol on the blocklist, which the server ignores', () {
      expect(
        allowList.permits(
          ServiceRequest(
            HttpMethod.get,
            'api/v1/blocklist',
            query: {
              'protocols': ['usenet'],
            },
          ),
        ),
        isFalse,
      );
    });
  });
}
