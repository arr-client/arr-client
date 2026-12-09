import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';
import 'support.dart';

const _keys = {
  WantedSort.releaseDate: 'releaseDate',
  WantedSort.title: 'books.title',
  WantedSort.artist: 'authorMetadata.sortName',
  WantedSort.lastSearch: 'books.lastSearchTime',
};

const _numbers = {
  HistoryEventType.grabbed: 1,
  HistoryEventType.imported: 3,
  HistoryEventType.failed: 4,
  HistoryEventType.deleted: 5,
  HistoryEventType.renamed: 6,
  HistoryEventType.retagged: 9,
  HistoryEventType.ignored: 10,
};

const _versions = [recordedVersion, bookshelfVersion];

WantedControls _wanted(Harness harness) => harness.wanted as WantedControls;

HistoryControls _history(Harness harness) => harness.history as HistoryControls;

ImportLists _lists(Harness harness) {
  final lookup = harness.lookup;
  expect(lookup, isA<ImportLists>());
  return lookup as ImportLists;
}

Map<String, List<String>> _query(Harness harness, String path) => harness
    .server
    .requests
    .singleWhere((request) => request.path == 'api/v1/$path')
    .query;

void _serve(Harness harness, String path, String fixture, String version) =>
    harness.server.overrides[path] = FakeReadarr.body(
      File('test/fixtures/$version/$fixture.json').readAsStringSync(),
    );

List<Map<String, Object?>> _page(String fixture, String version) =>
    (record(fixture, version)['records']! as List<Object?>)
        .cast<Map<String, Object?>>();

int _quality(Map<String, Object?> record) =>
    ((record['quality']! as Map)['quality']! as Map)['id']! as int;

Harness _recorded(String version) {
  final harness = Harness();
  _serve(harness, 'history', 'controls_history', version);
  _serve(harness, 'blocklist', 'controls_blocklist', version);
  _serve(harness, 'book', 'controls_books_of_blocklist', version);
  _serve(harness, 'qualitydefinition', 'controls_qualitydefinition', version);
  return harness;
}

void main() {
  group('wanted', () {
    test('offers four orders and monitors books alone', () {
      final controls = _wanted(Harness());

      expect(controls.sorts, _keys.keys.toList());
      expect(controls.monitorable, {MediaKind.book});
    });

    for (final path in ['wanted/missing', 'wanted/cutoff']) {
      for (final MapEntry(key: sort, value: key) in _keys.entries) {
        for (final ascending in [true, false]) {
          test('$path asks for $key, ascending $ascending', () async {
            final harness = Harness();
            final query = WantedQuery(sort: sort, ascending: ascending);

            await ok(
              path == 'wanted/missing'
                  ? _wanted(harness).missingBy(query)
                  : _wanted(harness).cutoffUnmetBy(query),
            );

            final sent = _query(harness, path);
            expect(sent['sortKey'], [key]);
            expect(sent['sortDirection'], [
              ascending ? 'ascending' : 'descending',
            ]);
            expect(sent['monitored'], ['true']);
            expect(sent['includeAuthor'], ['true']);
          });
        }
      }
    }

    test('lists the newest release first unless another is chosen', () async {
      final controls = _wanted(Harness()) as WantedDefaultOrder;

      expect(
        controls.defaultOrder,
        const WantedQuery(sort: WantedSort.releaseDate),
      );
    });

    test('asks for unmonitored books', () async {
      final harness = Harness();

      await ok(_wanted(harness).missingBy(const WantedQuery(monitored: false)));

      expect(_query(harness, 'wanted/missing')['monitored'], ['false']);
    });

    test('asks for release date for an order it does not offer', () async {
      final harness = Harness();

      await ok(
        _wanted(harness).missingBy(
          const WantedQuery(sort: WantedSort.airDate, ascending: true),
        ),
      );

      final sent = _query(harness, 'wanted/missing');
      expect(sent['sortKey'], ['releaseDate']);
      expect(sent['sortDirection'], ['descending']);
    });

    for (final version in _versions) {
      test('$version: keeps the release date and last search', () async {
        final harness = Harness();
        _serve(
          harness,
          'wanted/missing',
          'controls_wanted_last_search',
          version,
        );
        final raw = _page('controls_wanted_last_search', version);

        final books = (await ok(
          _wanted(harness).missingBy(const WantedQuery()),
        )).items.cast<Book>();

        expect(
          [for (final book in books) book.lastSearchTime],
          [
            for (final r in raw)
              switch (r['lastSearchTime']) {
                final String time => DateTime.parse(time),
                _ => null,
              },
          ],
        );
        expect(
          [for (final book in books) book.releaseDate],
          [for (final r in raw) DateTime.parse(r['releaseDate']! as String)],
        );
        expect(books.first.lastSearchTime, isNotNull);
        expect(books.last.lastSearchTime, isNull);
      });

      test('$version: a book of an unmonitored author reads Unmonitored and '
          'keeps its own flag', () async {
        final harness = Harness()..server.queue.clear();
        _serve(
          harness,
          'wanted/missing',
          'controls_wanted_unmonitored',
          version,
        );
        final raw = _page('controls_wanted_unmonitored', version);
        expect(
          raw.any(
            (r) =>
                r['monitored'] == true &&
                (r['author']! as Map)['monitored'] == false,
          ),
          isTrue,
        );

        final books = (await ok(
          _wanted(harness).missingBy(const WantedQuery(monitored: false)),
        )).items;

        expect(
          books.map((book) => book.state),
          everyElement(ItemState.unmonitored),
        );
        expect(books.map((book) => book.monitored), [
          for (final r in raw) r['monitored'],
        ]);
      });
    }

    for (final monitored in [true, false]) {
      test('sets monitored $monitored with one request', () async {
        final harness = Harness();

        await ok(
          _wanted(harness).setMonitored([bookRef(8), bookRef(10)], monitored),
        );

        final request = harness.server.requests.single;
        expect(request.method, HttpMethod.put);
        expect(request.path, 'api/v1/book/monitor');
        expect(sentBody(request), {
          'bookIds': [8, 10],
          'monitored': monitored,
        });
      });
    }

    test('says a book the server no longer has is gone', () async {
      expect(
        await failureOf(_wanted(Harness()).setMonitored([bookRef(999)], true)),
        isA<NotFound>(),
      );
    });

    for (final (name, items) in <(String, List<ItemRef>)>[
      ('nothing', const []),
      ('an author', [authorRef(1)]),
      (
        'a book of another instance',
        [const ItemRef(instanceId: 'i2', kind: MediaKind.book, remoteId: 8)],
      ),
    ]) {
      test('refuses $name and sends nothing', () async {
        final harness = Harness();

        await expectProgrammingError(
          () async => _wanted(harness).setMonitored(items, true),
        );

        expect(harness.server.requests, isEmpty);
      });
    }
  });

  group('history', () {
    test('offers seven kinds of event', () {
      expect(_history(Harness()).kinds, _numbers.keys.toList());
    });

    for (final MapEntry(key: type, value: number) in _numbers.entries) {
      test('asks for ${type.name} as event $number', () async {
        final harness = Harness();

        await ok(
          _history(harness).historyFiltered(HistoryFilter(eventType: type)),
        );

        final sent = _query(harness, 'history');
        expect(sent['eventType'], ['$number']);
        expect(sent['includeAuthor'], ['true']);
        expect(sent['includeBook'], ['true']);
      });
    }

    for (final version in _versions) {
      test('$version: keeps the qualities chosen on the device', () async {
        final harness = _recorded(version);

        final page = await ok(
          _history(harness)
              .historyFiltered(const HistoryFilter(qualities: {2, 4})),
        );

        expect(page.items.map((event) => event.id), [
          for (final r in _page('controls_history', version))
            if (const {2, 4}.contains(_quality(r))) r['id'],
        ]);
        expect(page.items, isNotEmpty);
        expect(_query(harness, 'history').keys, isNot(contains('quality')));
      });

      test('$version: offers the qualities of the server alone', () async {
        final harness = _recorded(version);

        final choices = await ok(_history(harness).choices());

        expect(
          choices.qualities.map((quality) => quality.name),
          containsAll(['EPUB', 'M4B']),
        );
        expect(choices.languages, isEmpty);
        expect(choices.series, isEmpty);
        expect(harness.server.requests.single.path, 'api/v1/qualitydefinition');
      });

      test('$version: keeps the protocol chosen on the device and names '
          'what is left', () async {
        final harness = _recorded(version);

        final page = await ok(
          _history(harness).blocklistFiltered(
            const BlocklistFilter(protocols: {DownloadProtocol.usenet}),
          ),
        );

        expect(page.items.map((entry) => entry.protocol), [
          DownloadProtocol.usenet,
        ]);
        expect(page.total, isNull);
        expect(page.items.single.subjectKind, MediaKind.book);
        expect(_query(harness, 'blocklist').keys.toSet(), {
          'page',
          'pageSize',
          'sortKey',
          'sortDirection',
        });
        expect(_query(harness, 'book')['bookIds'], ['3']);
      });
    }

    test(
      'keeps whether there are more pages when a page matches none',
      () async {
        final harness = Harness();
        final one = harness.server.history.first;
        harness.server.history
          ..clear()
          ..addAll(List.generate(60, (index) => {...one, 'id': index + 1}));

        final page = await ok(
          _history(harness)
              .historyFiltered(const HistoryFilter(qualities: {99})),
        );

        expect(page.items, isEmpty);
        expect(page.hasMore, isTrue);
      },
    );

    test(
      'keeps whether there are more blocklist pages when a page matches none',
      () async {
        final harness = Harness();
        final one = {...harness.server.blocklist.first, 'protocol': 'usenet'};
        harness.server.blocklist
          ..clear()
          ..addAll(List.generate(60, (index) => {...one, 'id': index + 1}));

        final page = await ok(
          _history(harness).blocklistFiltered(
            const BlocklistFilter(protocols: {DownloadProtocol.torrent}),
          ),
        );

        expect(page.items, isEmpty);
        expect(page.page, 1);
        expect(page.hasMore, isTrue);
      },
    );

    for (final (name, filter) in <(String, HistoryFilter)>[
      ('a series', HistoryFilter(series: {authorRef(1)})),
      ('a language', const HistoryFilter(languages: {1})),
      (
        'a kind it is not asked for',
        const HistoryFilter(eventType: HistoryEventType.other),
      ),
    ]) {
      test('shows nothing, and asks nothing, for $name', () async {
        final harness = Harness();

        final page = await ok(_history(harness).historyFiltered(filter));

        expect(page.items, isEmpty);
        expect(page.hasMore, isFalse);
        expect(harness.server.requests, isEmpty);
      });
    }

    test(
      'the blocklist shows nothing, and asks nothing, for a series',
      () async {
        final harness = Harness();

        final page = await ok(
          _history(harness)
              .blocklistFiltered(BlocklistFilter(series: {authorRef(1)})),
        );

        expect(page.items, isEmpty);
        expect(harness.server.requests, isEmpty);
      },
    );
  });

  group('import lists', () {
    for (final (version, kinds) in [
      (
        recordedVersion,
        [
          ImportListKind.goodreads,
          ImportListKind.goodreads,
          ImportListKind.other,
          ImportListKind.program,
        ],
      ),
      (
        bookshelfVersion,
        [
          ImportListKind.goodreads,
          ImportListKind.goodreads,
          ImportListKind.hardcover,
          ImportListKind.other,
          ImportListKind.program,
        ],
      ),
    ]) {
      test(
        '$version: reads each list with what it monitors and its profiles',
        () async {
          final harness = Harness();
          _serve(harness, 'importlist', 'importlist', version);
          _serve(
            harness,
            'qualityprofile',
            'importlist_qualityprofile',
            version,
          );
          _serve(
            harness,
            'metadataprofile',
            'importlist_metadataprofile',
            version,
          );
          final raw = records('importlist', version);
          String named(String fixture, Object? id) =>
              byId(records(fixture, version), id! as int)['name']! as String;

          final lists = await ok(_lists(harness).importLists());

          expect(lists.map((list) => list.kind), kinds);
          for (final (index, list) in lists.indexed) {
            final r = raw[index];
            expect(list.id, r['id']);
            expect(list.name, r['name']);
            expect(list.implementation, r['implementationName']);
            expect(list.addsAutomatically, r['enableAutomaticAdd']);
            expect(list.searchesForMissing, r['shouldSearch']);
            expect(list.monitor?.id, r['shouldMonitor']);
            expect(list.rootFolder, r['rootFolderPath']);
            expect(
              list.qualityProfile,
              named('importlist_qualityprofile', r['qualityProfileId']),
            );
            expect(
              list.metadataProfile,
              named('importlist_metadataprofile', r['metadataProfileId']),
            );
          }
          expect(harness.server.writes, isEmpty);
        },
      );
    }

    test('reads no profile when there is no list', () async {
      final harness = Harness();
      harness.server.overrides['importlist'] = FakeReadarr.body('[]');

      expect(await ok(_lists(harness).importLists()), isEmpty);
      expect(harness.server.requests, hasLength(1));
    });

    test('fails when the lists cannot be read', () async {
      final harness = Harness();
      harness.server.overrides['importlist'] = FakeReadarr.body(
        '',
        status: 500,
      );

      expect(
        await failureOf(_lists(harness).importLists()),
        isA<ServerError>(),
      );
    });

    test('keeps the lists when a profile cannot be read', () async {
      final harness = Harness();
      _serve(harness, 'importlist', 'importlist', recordedVersion);
      harness.server.overrides['qualityprofile'] = FakeReadarr.body(
        '',
        status: 500,
      );

      final lists = await ok(_lists(harness).importLists());

      expect(lists, isNotEmpty);
      expect(lists.map((list) => list.qualityProfile), everyElement(isNull));
    });

    test('refuses a list without a name', () async {
      final harness = Harness();
      harness.server.overrides['importlist'] = FakeReadarr.body(
        jsonEncode([
          {'id': 1},
        ]),
      );

      expect(
        await failureOf(_lists(harness).importLists()),
        isA<MalformedResponse>(),
      );
    });
  });

  group('the allow list', () {
    ServiceRequest read(String path, Map<String, List<String>> query) =>
        ServiceRequest(HttpMethod.get, 'api/v1/$path', query: query);

    for (final (name, request) in <(String, ServiceRequest)>[
      (
        'a sort key that is not recorded',
        read('wanted/missing', {
          'sortKey': ['books.added'],
        }),
      ),
      (
        'a direction that is not one',
        read('wanted/cutoff', {
          'sortDirection': ['up'],
        }),
      ),
      (
        'an event no filter sends',
        read('history', {
          'eventType': ['8'],
        }),
      ),
      (
        'a quality on history, which the server ignores',
        read('history', {
          'quality': ['2'],
        }),
      ),
      (
        'a protocol on the blocklist, which the server ignores',
        read('blocklist', {
          'protocols': ['usenet'],
        }),
      ),
      (
        'a write of an import list',
        ServiceRequest(HttpMethod.post, 'api/v1/importlist'),
      ),
      (
        'another field with book/monitor',
        ServiceRequest(
          HttpMethod.put,
          'api/v1/book/monitor',
          body: const JsonBody({
            'bookIds': [1],
            'monitored': true,
            'deleteFiles': true,
          }),
        ),
      ),
    ]) {
      test('refuses $name', () {
        expect(allowList.permits(request), isFalse);
      });
    }
  });
}
