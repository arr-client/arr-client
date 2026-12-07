import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'activity_support.dart';
import 'library_support.dart';

ItemRef _series(int id) =>
    ItemRef(instanceId: instanceId, kind: MediaKind.series, remoteId: id);

HistoryControls _controls(Activity activity) =>
    activity.history as HistoryControls;

Map<String, List<String>> _asked(Activity activity, String path) => activity
    .server
    .requests
    .singleWhere((request) => request.path == 'api/v3/$path')
    .query;

Result<ServiceResponse, HttpError> _blocklistOf(List<String> protocols) {
  final page = Map<String, Object?>.of(
    fixture('blocklist')! as Map<String, Object?>,
  );
  final rows = records(page['records']);
  return jsonAnswer({
    ...page,
    'records': [
      for (var index = 0; index < rows.length; index++)
        {...rows[index], 'protocol': protocols[index]},
    ],
  });
}

void main() {
  test('Radarr offers the history controls', () {
    expect(Activity().history, isA<HistoryControls>());
  });

  group('history filters', () {
    test('an empty filter asks for the plain page with the movie', () async {
      final activity = Activity();

      final page = await succeed(
        _controls(activity).historyFiltered(const HistoryFilter()),
      );

      final query = _asked(activity, 'history');
      expect(query['page'], ['1']);
      expect(query['includeMovie'], ['true']);
      expect(query['sortKey'], ['date']);
      expect(query['sortDirection'], ['descending']);
      for (final name in ['eventType', 'movieIds', 'quality', 'languages']) {
        expect(query, isNot(contains(name)), reason: name);
      }
      expect(page.items, isNotEmpty);
      expect(activity.server.writes, isEmpty);
    });

    const kinds = {
      HistoryEventType.grabbed: '1',
      HistoryEventType.imported: '3',
      HistoryEventType.failed: '4',
      HistoryEventType.deleted: '6',
      HistoryEventType.renamed: '8',
      HistoryEventType.ignored: '9',
    };
    for (final MapEntry(key: type, value: number) in kinds.entries) {
      test('asks the server for ${type.name} as event type $number', () async {
        final activity = Activity();

        await succeed(
          _controls(activity).historyFiltered(HistoryFilter(eventType: type)),
        );

        expect(_asked(activity, 'history')['eventType'], [number]);
      });
    }

    test('asks for no event type for the kinds it has no number for', () async {
      final activity = Activity();

      await succeed(
        _controls(activity).historyFiltered(
          const HistoryFilter(eventType: HistoryEventType.other),
        ),
      );

      expect(_asked(activity, 'history'), isNot(contains('eventType')));
    });

    test('asks for the event type, qualities and languages together', () async {
      final activity = Activity();

      await succeed(
        _controls(activity).historyFiltered(
          const HistoryFilter(
            eventType: HistoryEventType.failed,
            qualities: {3, 7},
            languages: {1},
          ),
          page: 2,
        ),
      );

      final query = _asked(activity, 'history');
      expect(query['page'], ['2']);
      expect(query['eventType'], ['4']);
      expect(query['quality'], unorderedEquals(['3', '7']));
      expect(query['languages'], ['1']);
    });

    test('offers the six kinds, and shows nothing for retagged', () async {
      final activity = Activity();

      final page = await succeed(
        _controls(activity).historyFiltered(
          const HistoryFilter(eventType: HistoryEventType.retagged),
        ),
      );

      expect(_controls(activity).kinds, historyFilterKinds);
      expect(activity.server.requests, isEmpty);
      expect(page.items, isEmpty);
      expect(page.hasMore, isFalse);
    });

    test('asks nothing when a series of another service is chosen', () async {
      final activity = Activity();

      final page = await succeed(
        _controls(activity)
            .historyFiltered(HistoryFilter(series: {_series(2)})),
      );

      expect(activity.server.requests, isEmpty);
      expect(page.items, isEmpty);
      expect(page.hasMore, isFalse);
      expect(page.page, 1);
    });

    test('the plain history also names the movie', () async {
      final activity = Activity();

      await succeed(activity.history.history());

      expect(_asked(activity, 'history')['includeMovie'], ['true']);
    });

    test(
      'reads the title of the movie, the quality and the languages',
      () async {
        final activity = Activity();
        final rows = pageRecords('history_activity');
        activity.server.answers['api/v3/history'] = jsonAnswer({
          ...fixture('history_activity')! as Map<String, Object?>,
          'records': [
            {
              ...rows.first,
              'movie': {'title': 'A Trip to the Moon'},
            },
            ...rows.skip(1),
          ],
        });

        final page = await succeed(
          _controls(activity).historyFiltered(const HistoryFilter()),
        );

        final first = page.items.first;
        expect(first.seriesTitle, 'A Trip to the Moon');
        expect(first.quality?.name, isNotEmpty);
        expect(first.languages, isNotEmpty);
        expect(page.items.last.seriesTitle, isNull);
      },
    );

    test('lists what the server recorded of a grab and an import', () async {
      final activity = Activity();

      final page = await succeed(
        _controls(activity).historyFiltered(const HistoryFilter()),
      );

      final grab = page.items.firstWhere(
        (event) => event.eventType == HistoryEventType.grabbed,
      );
      expect(grab.details, contains('releaseGroup'));
      expect(grab.details, contains('indexer'));
      expect(grab.details, contains('downloadClientName'));
      final imported = page.items.firstWhere(
        (event) => event.eventType == HistoryEventType.imported,
      );
      expect(imported.details['importedPath'], isNotEmpty);
    });

    test('passes on a failed read', () async {
      final activity = Activity()
        ..server.down = failedAnswer(const ServerError(), status: 500);

      final failure = await failureOf(
        _controls(activity).historyFiltered(const HistoryFilter()),
      );

      expect(failure, isA<ServerError>());
    });
  });

  group('blocklist filters', () {
    test('an empty filter asks for the plain page', () async {
      final activity = Activity();

      await succeed(
        _controls(activity).blocklistFiltered(const BlocklistFilter()),
      );

      final query = _asked(activity, 'blocklist');
      expect(query['page'], ['1']);
      expect(query, isNot(contains('movieIds')));
      expect(query, isNot(contains('protocols')));
    });

    test('asks for the one protocol', () async {
      final activity = Activity();

      await succeed(
        _controls(activity).blocklistFiltered(
          const BlocklistFilter(protocols: {DownloadProtocol.usenet}),
          page: 3,
        ),
      );

      final query = _asked(activity, 'blocklist');
      expect(query['protocols'], ['usenet']);
      expect(query['page'], ['3']);
    });

    test('asks for no protocol when both are chosen', () async {
      final activity = Activity();

      await succeed(
        _controls(activity).blocklistFiltered(
          const BlocklistFilter(
            protocols: {DownloadProtocol.torrent, DownloadProtocol.usenet},
          ),
        ),
      );

      expect(_asked(activity, 'blocklist'), isNot(contains('protocols')));
    });

    test(
      'keeps what matches even when the server ignores the filter',
      () async {
        final activity = Activity();
        activity.server.answers['api/v3/blocklist'] = _blocklistOf([
          'torrent',
          'usenet',
        ]);

        final usenet = await succeed(
          _controls(activity).blocklistFiltered(
            const BlocklistFilter(protocols: {DownloadProtocol.usenet}),
          ),
        );
        final torrent = await succeed(
          _controls(activity).blocklistFiltered(
            const BlocklistFilter(protocols: {DownloadProtocol.torrent}),
          ),
        );

        expect(usenet.items.map((entry) => entry.protocol), [
          DownloadProtocol.usenet,
        ]);
        expect(torrent.items.map((entry) => entry.protocol), [
          DownloadProtocol.torrent,
        ]);
      },
    );

    test('asks nothing when a series of another service is chosen', () async {
      final activity = Activity();

      final page = await succeed(
        _controls(activity)
            .blocklistFiltered(BlocklistFilter(series: {_series(1)})),
      );

      expect(activity.server.requests, isEmpty);
      expect(page.items, isEmpty);
      expect(page.hasMore, isFalse);
    });

    test('reads the protocol, indexer and reason of an entry', () async {
      final activity = Activity();

      final page = await succeed(
        _controls(activity).blocklistFiltered(const BlocklistFilter()),
      );

      final entry = page.items.first;
      expect(entry.protocol, DownloadProtocol.torrent);
      expect(entry.indexer, isNotEmpty);
      expect(entry.reason, isNotEmpty);
      expect(entry.seriesTitle, isNotEmpty);
      expect(entry.itemRef?.kind, MediaKind.movie);
    });

    test('removes the listed entries in one request', () async {
      final activity = Activity();

      await succeed(activity.history.unblock([3, 1, 2]));

      final request = activity.server.requests.single;
      expect(request.method, HttpMethod.delete);
      expect(request.path, 'api/v3/blocklist/bulk');
      expect(sent(request), {
        'ids': [3, 1, 2],
      });
    });
  });

  group('choices', () {
    test('lists the qualities and languages the server knows', () async {
      final activity = Activity();

      final choices = await succeed(_controls(activity).choices());

      expect(
        [for (final request in activity.server.requests) request.path],
        ['api/v3/qualitydefinition', 'api/v3/language'],
      );
      expect(choices.qualities, isNotEmpty);
      expect(choices.languages.map((l) => l.id), everyElement(isNonNegative));
      expect(choices.languages.map((l) => l.name), contains('English'));
      expect(choices.series, isEmpty);
      expect(activity.server.writes, isEmpty);
    });

    test('fails when the server does not answer', () async {
      final activity = Activity()
        ..server.down = failedAnswer(const ServerError(), status: 500);

      expect(await failureOf(_controls(activity).choices()), isNotNull);
    });
  });
}
