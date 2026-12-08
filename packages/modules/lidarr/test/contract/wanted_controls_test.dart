import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';
import 'support.dart';

const _keys = {
  WantedSort.releaseDate: 'releaseDate',
  WantedSort.title: 'albums.title',
  WantedSort.artist: 'artists.sortName',
  WantedSort.lastSearch: 'lastSearchTime',
};

Harness _harness() => Harness();

WantedControls _controls(Harness harness) => harness.wanted as WantedControls;

Map<String, List<String>> _query(Harness harness, String path) => harness
    .server
    .requests
    .singleWhere((request) => request.path == 'api/v1/$path')
    .query;

void _serve(Harness harness, String path, String fixture) =>
    harness.server.overrides[path] = FakeLidarr.body(
      jsonEncode(record(fixture)),
    );

void main() {
  test('offers four orders, all of them recorded', () {
    expect(_controls(_harness()).sorts, _keys.keys.toList());
  });

  for (final (version, offered) in <(String?, bool)>[
    ('2.0.7.3849', false),
    ('2.6.2.4379', false),
    ('2.6.3.4389', true),
    ('2.14.5.4836', true),
    ('3.1.6.5079', true),
    ('nightly', false),
    (null, false),
  ]) {
    test('offers the last search order on $version: $offered', () {
      final controls = _controls(Harness(version: version));

      expect(controls.sorts.contains(WantedSort.lastSearch), offered);
    });
  }

  test('monitors albums and nothing else', () {
    expect(_controls(_harness()).monitorable, {MediaKind.album});
  });

  group('the lists', () {
    for (final (name, path, read)
        in <
          (
            String,
            String,
            ServiceResult<ResultPage<LibraryItem>> Function(
              WantedControls controls,
              WantedQuery query,
            ),
          )
        >[
          ('missing', 'wanted/missing', (c, q) => c.missingBy(q)),
          ('cutoff unmet', 'wanted/cutoff', (c, q) => c.cutoffUnmetBy(q)),
        ]) {
      group(name, () {
        for (final MapEntry(key: sort, value: key) in _keys.entries) {
          for (final ascending in [true, false]) {
            test(
              'asks for $key ${ascending ? 'ascending' : 'descending'}',
              () async {
                final harness = _harness();

                await ok(
                  read(
                    _controls(harness),
                    WantedQuery(sort: sort, ascending: ascending),
                  ),
                );

                final query = _query(harness, path);
                expect(query['sortKey'], [key]);
                expect(query['sortDirection'], [
                  ascending ? 'ascending' : 'descending',
                ]);
                expect(query['monitored'], ['true']);
                expect(query['includeArtist'], ['true']);
              },
            );
          }
        }

        for (final monitored in [true, false]) {
          test('asks for monitored=$monitored', () async {
            final harness = _harness();

            await ok(
              read(
                _controls(harness),
                WantedQuery(sort: WantedSort.title, monitored: monitored),
              ),
            );

            expect(_query(harness, path)['monitored'], ['$monitored']);
          });
        }

        test(
          'answers an order it does not offer in release date order',
          () async {
            final harness = _harness();

            await ok(
              read(
                _controls(harness),
                const WantedQuery(sort: WantedSort.airDate, ascending: true),
              ),
            );

            final query = _query(harness, path);
            expect(query['sortKey'], ['releaseDate']);
            expect(query['sortDirection'], ['descending']);
          },
        );

        test('sends only requests the allow list permits', () async {
          final harness = _harness();

          for (final sort in _keys.keys) {
            await ok(read(_controls(harness), WantedQuery(sort: sort)));
          }

          expect(
            harness.server.requests.map((request) => request.method).toSet(),
            {HttpMethod.get},
          );
        });
      });
    }
  });

  test('the plain lists ask for release date, newest first', () async {
    final harness = _harness();

    await ok(harness.wanted.missing());
    await ok(harness.wanted.cutoffUnmet());

    for (final path in ['wanted/missing', 'wanted/cutoff']) {
      final query = _query(harness, path);
      expect(query['sortKey'], ['releaseDate']);
      expect(query['sortDirection'], ['descending']);
      expect(query['monitored'], ['true']);
    }
  });

  test('keeps the time of the last search of each album', () async {
    final harness = _harness();

    final items = (await ok(harness.wanted.missing())).items.cast<Album>();

    expect(items, isNotEmpty);
    for (final (index, raw) in pageRecords('overview_wanted_missing').indexed) {
      expect(
        items[index].lastSearchTime,
        DateTime.parse(raw['lastSearchTime']! as String),
      );
    }
  });

  test('an album the server never searched has no time', () async {
    final harness = _harness();
    _serve(harness, 'wanted/missing', 'overview_wanted_never_searched');
    final raw = pageRecords('overview_wanted_never_searched');
    expect(raw, everyElement(isNot(contains('lastSearchTime'))));

    final page = await ok(harness.wanted.missing());

    expect(page.items.cast<Album>().map((album) => album.lastSearchTime), [
      null,
      null,
    ]);
    expect(page.hasMore, isTrue);
  });

  test('reads albums that are not monitored', () async {
    final harness = _harness();
    _serve(harness, 'wanted/missing', 'overview_wanted_unmonitored');

    final page = await ok(
      _controls(harness).missingBy(const WantedQuery(monitored: false)),
    );

    expect(page.items, hasLength(1));
    expect(page.items.single.monitored, isFalse);
    expect(page.items.single.ref.kind, MediaKind.album);
  });

  group('monitor selected', () {
    for (final monitored in [true, false]) {
      test('sends one request to set $monitored, for each album', () async {
        final harness = _harness();

        await ok(
          _controls(harness)
              .setMonitored([albumRef(3), albumRef(1)], monitored),
        );

        expect(harness.asked, [
          line(HttpMethod.get, 'command'),
          line(HttpMethod.put, 'album/monitor'),
        ]);
        expect(sentBody(harness.server.writes.single), {
          'albumIds': [3, 1],
          'monitored': monitored,
        });
      });
    }

    for (final (name, items) in <(String, List<ItemRef>)>[
      ('nothing', const []),
      ('an artist', [artistRef(1)]),
      ('a track', [trackRef(1)]),
      (
        'an album of another instance',
        [const ItemRef(instanceId: 'i2', kind: MediaKind.album, remoteId: 1)],
      ),
      ('an album among a track', [albumRef(1), trackRef(2)]),
    ]) {
      test('refuses $name and sends nothing', () async {
        final harness = _harness();

        await expectProgrammingError(
          () async => _controls(harness).setMonitored(items, true),
        );

        expect(harness.server.requests, isEmpty);
      });
    }

    test('reports a server that refuses', () async {
      final harness = _harness();
      harness.server.writeAnswer = FakeLidarr.body(
        '{"message":"no"}',
        status: 400,
      );

      expect(
        await failureOf(_controls(harness).setMonitored([albumRef(1)], true)),
        isA<Validation>(),
      );
    });

    test('says the outcome is unknown when the gateway gave up', () async {
      final harness = _harness();
      harness.server.writeAnswer = FakeLidarr.body(
        '',
        status: 504,
        write: true,
      );

      expect(
        await failureOf(_controls(harness).setMonitored([albumRef(1)], true)),
        isA<OutcomeUnknown>(),
      );
    });
  });

  group('the allow list', () {
    ServiceRequest read(String path, Map<String, List<String>> query) =>
        ServiceRequest(HttpMethod.get, 'api/v1/$path', query: query);

    for (final path in ['wanted/missing', 'wanted/cutoff']) {
      for (final key in _keys.values) {
        test('permits $path sorted by $key', () {
          expect(
            allowList.permits(
              read(path, {
                'sortKey': [key],
                'sortDirection': ['ascending'],
                'monitored': ['false'],
              }),
            ),
            isTrue,
          );
        });
      }

      for (final (name, query) in <(String, Map<String, List<String>>)>[
        (
          'a sort key that is not recorded',
          {
            'sortKey': ['albums.added'],
          },
        ),
        (
          'a direction that is not one',
          {
            'sortDirection': ['up'],
          },
        ),
        (
          'a monitored value that is not a flag',
          {
            'monitored': ['maybe'],
          },
        ),
        (
          'a name that is not listed',
          {
            'artistIds': ['1'],
          },
        ),
      ]) {
        test('refuses $path with $name', () {
          expect(allowList.permits(read(path, query)), isFalse);
        });
      }
    }

    test('permits only the body of album/monitor', () {
      ServiceRequest put(Object body) => ServiceRequest(
        HttpMethod.put,
        'api/v1/album/monitor',
        body: JsonBody(body),
      );

      expect(
        allowList.permits(
          put({
            'albumIds': [1],
            'monitored': true,
          }),
        ),
        isTrue,
      );
      expect(
        allowList.permits(
          put({
            'albumIds': [1],
            'monitored': 'yes',
          }),
        ),
        isFalse,
      );
      expect(
        allowList.permits(
          put({
            'albumIds': [1],
            'monitored': true,
            'deleteFiles': true,
          }),
        ),
        isFalse,
      );
    });
  });
}
