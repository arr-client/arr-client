import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';
import 'library_support.dart';
import 'manage_support.dart';
import 'overview_support.dart';

const _keys = {
  WantedSort.title: 'movieMetadata.sortTitle',
  WantedSort.inCinemas: 'movieMetadata.inCinemas',
  WantedSort.digitalRelease: 'movieMetadata.digitalRelease',
  WantedSort.physicalRelease: 'movieMetadata.physicalRelease',
  WantedSort.added: 'movies.added',
  WantedSort.lastSearch: 'movies.lastSearchTime',
};

const _common = [
  WantedSort.title,
  WantedSort.inCinemas,
  WantedSort.digitalRelease,
  WantedSort.physicalRelease,
];

Harness _harness(String? version) {
  final harness = Harness(null, version);
  harness.serve('wanted/missing', object('overview_wanted_missing'));
  harness.serve('wanted/cutoff', object('overview_wanted_cutoff'));
  return harness;
}

WantedControls _controls(Harness harness) => harness.wanted as WantedControls;

Map<String, List<String>> _query(Harness harness, String path) =>
    harness.asked(path).single.query;

void main() {
  group('the orders offered', () {
    for (final (version, expected) in <(String?, List<WantedSort>)>[
      (null, _common),
      ('', _common),
      ('not a version', _common),
      ('5.6.0.8846', [..._common, WantedSort.added]),
      ('5.99.0.1', [..._common, WantedSort.added]),
      ('6.0.0.1', _common),
      ('7.0.3.10918', [..._common, WantedSort.lastSearch]),
      ('8.0.0.1', [..._common, WantedSort.lastSearch]),
    ]) {
      test('are $expected for ${version ?? 'an unknown version'}', () {
        expect(_controls(_harness(version)).sorts, expected);
      });
    }

    test('are only ones a movie has', () {
      expect(
        _controls(_harness('7.0.3.10918')).sorts,
        isNot(contains(WantedSort.airDate)),
      );
    });
  });

  test('monitors movies and nothing else', () {
    expect(_controls(_harness(null)).monitorable, {MediaKind.movie});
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
        for (final sort in WantedSort.values) {
          if (!_keys.containsKey(sort)) continue;
          for (final ascending in [true, false]) {
            test('asks for ${sort.name}, '
                '${ascending ? 'ascending' : 'descending'}', () async {
              final harness = _harness('7.0.3.10918');
              final controls = _controls(harness);
              final query = WantedQuery(sort: sort, ascending: ascending);

              await succeed(read(controls, query));

              final asked = _query(harness, path);
              final offered = controls.sorts.contains(sort);
              expect(asked['sortKey'], [
                offered ? _keys[sort] : _keys[WantedSort.title],
              ]);
              expect(asked['sortDirection'], [
                offered && !ascending ? 'descending' : 'ascending',
              ]);
              expect(asked['monitored'], ['true']);
              expect(asked.keys.toSet(), {
                'page',
                'pageSize',
                'sortKey',
                'sortDirection',
                'monitored',
              });
            });
          }
        }

        for (final monitored in [true, false]) {
          test('asks for ${monitored ? 'monitored' : 'unmonitored'}', () async {
            final harness = _harness('7.0.3.10918');

            await succeed(
              read(_controls(harness), WantedQuery(monitored: monitored)),
            );

            expect(_query(harness, path)['monitored'], ['$monitored']);
          });
        }

        test('falls back to the title for an order of series', () async {
          final harness = _harness('7.0.3.10918');

          await succeed(
            read(
              _controls(harness),
              const WantedQuery(sort: WantedSort.airDate),
            ),
          );

          final asked = _query(harness, path);
          expect(asked['sortKey'], ['movieMetadata.sortTitle']);
          expect(asked['sortDirection'], ['ascending']);
        });

        test('is read in the order of the plain list', () async {
          final harness = _harness('7.0.3.10918');

          await succeed(
            path == 'wanted/missing'
                ? harness.wanted.missing()
                : harness.wanted.cutoffUnmet(),
          );

          final asked = _query(harness, path);
          expect(asked['sortKey'], ['movieMetadata.sortTitle']);
          expect(asked['sortDirection'], ['ascending']);
          expect(asked['monitored'], ['true']);
        });

        test('asks the next page', () async {
          final harness = _harness('7.0.3.10918');

          await succeed(
            path == 'wanted/missing'
                ? _controls(harness).missingBy(const WantedQuery(), page: 3)
                : _controls(harness)
                      .cutoffUnmetBy(const WantedQuery(), page: 3),
          );

          expect(_query(harness, path)['page'], ['3']);
        });
      });
    }
  });

  group('the total of the missing list', () {
    for (final version in ['5.6.0.8846', '7.0.3.10918']) {
      test('is totalRecords of the recording of $version', () async {
        final recorded = jsonDecode(
          File('test/fixtures/versions/$version/wanted_missing.json')
              .readAsStringSync(),
        ) as Map<String, Object?>;
        final harness = _harness(version)..serve('wanted/missing', recorded);

        final page = await succeed(harness.wanted.missing());

        expect(recorded['totalRecords'], isA<int>());
        expect(page.total, recorded['totalRecords']);
        expect(page.items, hasLength(records(recorded['records']).length));
        expect(_query(harness, 'wanted/missing')['pageSize'], ['50']);
        expect(
          page.items.where((item) => item.state == ItemState.missing).length,
          lessThan(page.total!),
        );
        expect(
          page.items.where((item) => item.state == ItemState.unreleased),
          isNotEmpty,
        );
      });
    }
  });

  group('the allow list', () {
    ServiceRequest read(String path, Map<String, List<String>> query) =>
        ServiceRequest(HttpMethod.get, 'api/v3/$path', query: query);

    Map<String, List<String>> good([
      Map<String, List<String>> more = const {},
    ]) => {
      'page': ['1'],
      'pageSize': ['50'],
      'sortKey': ['movieMetadata.sortTitle'],
      'sortDirection': ['ascending'],
      'monitored': ['true'],
      ...more,
    };

    for (final path in ['wanted/missing', 'wanted/cutoff']) {
      test('permits the lists of $path', () {
        expect(allowList.permits(read(path, good())), isTrue);
        for (final key in _keys.values) {
          expect(
            allowList.permits(
              read(
                path,
                good({
                  'sortKey': [key],
                }),
              ),
            ),
            isTrue,
            reason: key,
          );
        }
      });

      for (final (name, change) in <(String, Map<String, List<String>>)>[
        (
          'another sort key',
          {
            'sortKey': ['movies.path'],
          },
        ),
        (
          'a bare sort key',
          {
            'sortKey': ['added'],
          },
        ),
        (
          'another direction',
          {
            'sortDirection': ['sideways'],
          },
        ),
        (
          'another monitored',
          {
            'monitored': ['maybe'],
          },
        ),
        (
          'another query key',
          {
            'includeMovie': ['true'],
          },
        ),
        (
          'a sort of series',
          {
            'sortKey': ['episodes.airDateUtc'],
          },
        ),
      ]) {
        test('refuses $path with $name', () {
          expect(allowList.permits(read(path, good(change))), isFalse);
        });
      }
    }
  });

  group('the monitoring write', () {
    ManageHarness editing() {
      final harness = ManageHarness();
      harness.radarr.routes['PUT movie/editor'] = replyJson(
        <Object>[],
        status: 202,
      );
      return harness;
    }

    WantedControls controls(ManageHarness harness) =>
        harness.wanted as WantedControls;

    for (final monitored in [true, false]) {
      test('sends one editor request, ${monitored ? 'on' : 'off'}', () async {
        final harness = editing();

        await succeed(
          controls(harness).setMonitored([movieRef(2), movieRef(5)], monitored),
        );

        expect(harness.sent, ['PUT movie/editor']);
        final request = harness.server.requests.single;
        expect(request.query, isEmpty);
        expect(sentBody(request), {
          'movieIds': [2, 5],
          'monitored': monitored,
        });
      });
    }

    test('sends no path and moves no files', () async {
      final harness = editing();

      await succeed(controls(harness).setMonitored([movieRef(2)], false));

      final body = sentBody(harness.server.requests.single)! as Map;
      expect(body.keys, unorderedEquals(['movieIds', 'monitored']));
    });

    test('sends nothing for no movies', () async {
      final harness = editing();

      expect(
        () => controls(harness).setMonitored(const [], true),
        throwsArgumentError,
      );
      expect(harness.sent, isEmpty);
    });

    for (final MapEntry(key: name, value: ref) in foreignRefs.entries) {
      test('sends nothing for a list with $name', () async {
        final harness = editing();

        expect(
          () => controls(harness).setMonitored([movieRef(2), ref], true),
          throwsArgumentError,
        );
        expect(harness.sent, isEmpty);
      });
    }

    for (final (failure, status) in writeFailures) {
      test('passes on ${failure.runtimeType} and is sent once', () async {
        final harness = editing();
        harness.radarr.routes['PUT movie/editor'] = failedAnswer(
          failure,
          status: status,
        );

        expect(
          await failureOf(controls(harness).setMonitored([movieRef(2)], true)),
          same(failure),
        );
        expect(harness.sent, ['PUT movie/editor']);
      });
    }
  });
}
