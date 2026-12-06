import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'overview_support.dart';
import 'support.dart';

typedef _List = ({
  String name,
  String path,
  List<int> ids,
  ItemState state,
  ServiceResult<ResultPage<LibraryItem>> Function(WantedProvider, int page)
  read,
});

final _lists = <_List>[
  (
    name: 'missing',
    path: 'wanted/missing',
    ids: [86, 85, 84],
    state: ItemState.missing,
    read: (wanted, page) => wanted.missing(page: page),
  ),
  (
    name: 'cutoff unmet',
    path: 'wanted/cutoff',
    ids: [40, 41, 42, 43, 44],
    state: ItemState.downloaded,
    read: (wanted, page) => wanted.cutoffUnmet(page: page),
  ),
];

List<Map<String, Object?>> _records(FakeOverview server, _List list) =>
    list.path == 'wanted/missing' ? server.missing : server.cutoff;

void main() {
  for (final list in _lists) {
    group(list.name, () {
      Future<ResultPage<LibraryItem>> read(
        FakeOverview server, [
        int page = 1,
      ]) => ok(list.read(Harness(server: server).wanted, page));

      test('asks for monitored episodes and their series', () async {
        final server = FakeOverview();

        await read(server);

        final request = server.asked(list.path).single;
        expect(request.method, HttpMethod.get);
        expect(request.query['includeSeries'], ['true']);
        expect(request.query['monitored'], ['true']);
        expect(request.query['page'], ['1']);
        expect(request.query['sortKey'], ['episodes.airDateUtc']);
        expect(request.query['sortDirection'], ['descending']);
        expect(
          request.query['includeEpisodeFile'],
          list.state == ItemState.downloaded ? ['true'] : null,
        );
        expect(server.requests.map((r) => r.path).toSet(), {
          'api/v3/${list.path}',
          'api/v3/queue',
          if (list.state == ItemState.downloaded) 'api/v3/qualityprofile',
        });
        expect(server.writes, isEmpty);
      });

      for (final sort in [
        WantedSort.title,
        WantedSort.airDate,
        WantedSort.lastSearch,
      ]) {
        for (final ascending in [true, false]) {
          for (final monitored in [true, false]) {
            test('is asked for ${sort.name} '
                '${ascending ? 'ascending' : 'descending'}, '
                '${monitored ? 'monitored' : 'unmonitored'}', () async {
              final server = FakeOverview();
              final wanted = Harness(server: server).wanted as WantedControls;
              final query = WantedQuery(
                sort: sort,
                ascending: ascending,
                monitored: monitored,
              );

              await ok(
                list.path == 'wanted/missing'
                    ? wanted.missingBy(query)
                    : wanted.cutoffUnmetBy(query),
              );

              final request = server.asked(list.path).single;
              expect(request.query['sortKey'], [
                switch (sort) {
                  WantedSort.title => 'series.sortTitle',
                  WantedSort.airDate => 'episodes.airDateUtc',
                  _ => 'episodes.lastSearchTime',
                },
              ]);
              expect(request.query['sortDirection'], [
                ascending ? 'ascending' : 'descending',
              ]);
              expect(request.query['monitored'], ['$monitored']);
              expect(server.writes, isEmpty);
            });
          }
        }
      }

      for (final sort in [
        WantedSort.inCinemas,
        WantedSort.digitalRelease,
        WantedSort.physicalRelease,
        WantedSort.added,
      ]) {
        test('is asked by air date, newest first, for ${sort.name}', () async {
          final server = FakeOverview();
          final wanted = Harness(server: server).wanted as WantedControls;

          await ok(
            list.path == 'wanted/missing'
                ? wanted.missingBy(WantedQuery(sort: sort, ascending: true))
                : wanted.cutoffUnmetBy(
                    WantedQuery(sort: sort, ascending: true),
                  ),
          );

          final request = server.asked(list.path).single;
          expect(request.query['sortKey'], ['episodes.airDateUtc']);
          expect(request.query['sortDirection'], ['descending']);
        });
      }

      test(
        'says when the server last searched, or that it never did',
        () async {
          final server = FakeOverview();
          final records = _records(server, list);
          expect(records.first.containsKey('lastSearchTime'), isFalse);
          records[1]['lastSearchTime'] = '2026-12-03T05:41:06Z';

          final items = (await read(server)).items.cast<Episode>();

          expect(items.first.lastSearchTime, isNull);
          expect(items[1].lastSearchTime, DateTime.utc(2026, 12, 3, 5, 41, 6));
        },
      );

      test('reads a last search time that has an offset as UTC', () async {
        final server = FakeOverview();
        _records(server, list).first['lastSearchTime'] =
            '2026-12-03T18:41:06+13:00';

        final item = (await read(server)).items.first as Episode;

        expect(item.lastSearchTime, DateTime.utc(2026, 12, 3, 5, 41, 6));
        expect(item.lastSearchTime!.isUtc, isTrue);
      });

      test('takes a last search time it cannot read for never', () async {
        final server = FakeOverview();
        _records(server, list).first['lastSearchTime'] = 'yesterday';

        final item = (await read(server)).items.first as Episode;

        expect(item.lastSearchTime, isNull);
      });

      test('marks a queued episode as downloading', () async {
        final server = FakeOverview()..enqueue(list.ids.first);

        final page = await read(server);

        expect(page.items.first.state, ItemState.downloading);
        expect(page.items.last.state, list.state);
      });

      for (final path in ['queue', list.path]) {
        test('fails when $path cannot be read', () async {
          final server = FakeOverview()..breaks(path);

          expect(
            await failureOf(list.read(Harness(server: server).wanted, 1)),
            isA<ServerError>(),
          );
          expect(server.asked(path), hasLength(1));
        });
      }

      test('takes a queue that is not found for a server error', () async {
        final server = FakeOverview()..breaks('queue', status: 404);

        expect(
          await failureOf(list.read(Harness(server: server).wanted, 1)),
          isA<ServerError>(),
        );
      });

      test('does not write to the cache', () async {
        final harness = Harness(server: FakeOverview());

        await ok(list.read(harness.wanted, 1));

        expect(
          await harness.cache.entry(MediaKind.episode, list.ids.first),
          isNull,
        );
      });

      test("lists episodes in the server's order", () async {
        final page = await read(FakeOverview());

        expect(page.items.map((item) => item.ref), [
          for (final id in list.ids) episodeRef(id),
        ]);
        expect(page.items, everyElement(isA<Episode>()));
        expect(page.items.map((item) => item.state).toSet(), {list.state});
        expect(page.page, 1);
        expect(page.hasMore, isFalse);
      });

      test('an item is the episode, under its series', () async {
        final server = FakeOverview();
        final record = _records(server, list).first;
        record['title'] = 'Signals';
        record['series'] = {
          ...record['series']! as Map<String, Object?>,
          'title': 'Slow Horses',
        };

        final episode = (await read(server)).items.first as Episode;

        expect(episode.title, 'Signals');
        expect(episode.parentTitle, 'Slow Horses');
        expect(episode.parent, seriesRef(record['seriesId']! as int));
        expect(episode.seasonNumber, record['seasonNumber']);
        expect(episode.episodeNumber, record['episodeNumber']);
        expect(
          episode.airDateUtc,
          DateTime.parse(record['airDateUtc']! as String),
        );
        expect(episode.monitored, isTrue);
        expect(episode.hasFile, record['hasFile']);
      });

      test('an anime episode has its absolute number', () async {
        final server = FakeOverview();
        final record = _records(server, list).first;
        record['absoluteEpisodeNumber'] = 105;
        record['series'] = {
          ...record['series']! as Map<String, Object?>,
          'seriesType': 'anime',
        };

        final episode = (await read(server)).items.first as Episode;

        expect(episode.seriesType, SeriesType.anime);
        expect(episode.absoluteEpisodeNumber, 105);
        expect(episode.episodeNumber, record['episodeNumber']);
      });

      test('a daily episode has the day it aired', () async {
        final server = FakeOverview();
        final record = _records(server, list).first;
        record['airDate'] = '2026-12-01';
        record['series'] = {
          ...record['series']! as Map<String, Object?>,
          'seriesType': 'daily',
        };

        final episode = (await read(server)).items.first as Episode;

        expect(episode.seriesType, SeriesType.daily);
        expect(episode.airDay, DateTime.utc(2026, 12, 1));
      });

      test('has further pages when the server has more', () async {
        final server = FakeOverview();
        final records = _records(server, list);
        final one = records.first;
        records
          ..clear()
          ..addAll([
            for (var id = 1; id <= 120; id++) {...one, 'id': id},
          ]);

        final first = await read(server);
        final size = first.items.length;
        final last = await read(server, (120 / size).ceil());

        expect(first.hasMore, isTrue);
        expect(last.hasMore, isFalse);
        expect(last.items.last.ref, episodeRef(120));
      });

      test('is empty when nothing is wanted', () async {
        final server = FakeOverview();
        _records(server, list).clear();

        final page = await read(server);

        expect(page.items, isEmpty);
        expect(page.hasMore, isFalse);
      });

      test('lists an episode whose series the record lacks', () async {
        final server = FakeOverview();
        final record = _records(server, list).first..remove('series');

        final episode = (await read(server)).items.first as Episode;

        expect(episode.parent, seriesRef(record['seriesId']! as int));
        expect(episode.parentTitle, isNull);
      });

      for (final field in ['id', 'seriesId', 'seasonNumber', 'episodeNumber']) {
        test('cannot understand an episode without $field', () async {
          final server = FakeOverview();
          _records(server, list).first.remove(field);

          expect(
            await failureOf(list.read(Harness(server: server).wanted, 1)),
            isA<MalformedResponse>(),
          );
        });
      }

      test('passes a failure on, asking once', () async {
        final server = FakeOverview()..goOffline();

        expect(
          await failureOf(list.read(Harness(server: server).wanted, 1)),
          isA<Unreachable>(),
        );
        expect(server.requests, hasLength(1));
      });
    });
  }

  group('cutoff unmet, with what the cutoff is', () {
    test('names the quality the profile stops at', () async {
      final server = FakeOverview();

      final page = await ok(Harness(server: server).wanted.cutoffUnmet());

      expect(
        page.items.cast<Episode>().map((e) => e.qualityCutoff),
        everyElement('Bluray-1080p'),
      );
      expect(server.asked('qualityprofile'), hasLength(1));
    });

    test(
      'leaves the cutoff out, and the list whole, if the profiles fail',
      () async {
        final server = FakeOverview()..breaks('qualityprofile');

        final page = await ok(Harness(server: server).wanted.cutoffUnmet());

        expect(page.items, hasLength(5));
        expect(page.items.cast<Episode>().map((e) => e.qualityCutoff), [
          null,
          null,
          null,
          null,
          null,
        ]);
      },
    );

    test(
      'leaves the cutoff out for a series whose profile is unknown',
      () async {
        final server = FakeOverview();
        final record = server.cutoff.first;
        record['series'] = {
          ...record['series']! as Map<String, Object?>,
          'qualityProfileId': 99,
        };

        final page = await ok(Harness(server: server).wanted.cutoffUnmet());

        expect((page.items.first as Episode).qualityCutoff, isNull);
        expect((page.items[1] as Episode).qualityCutoff, 'Bluray-1080p');
      },
    );

    test('the missing list does not ask for the profiles', () async {
      final server = FakeOverview();

      await ok(Harness(server: server).wanted.missing());

      expect(server.asked('qualityprofile'), isEmpty);
    });
  });

  test('offers the orders of episodes and monitors episodes', () {
    final wanted = Harness(server: FakeOverview()).wanted as WantedControls;

    expect(wanted.sorts, [
      WantedSort.title,
      WantedSort.airDate,
      WantedSort.lastSearch,
    ]);
    expect(wanted.monitorable, {MediaKind.episode});
  });
}
