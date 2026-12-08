import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _versions = ['4.0.0.748', '4.0.20.3014', '5.0.0.3041'];

class _Recorded extends FakeSonarr {
  _Recorded(this.version);

  final String version;

  String _file(String name) =>
      File('test/fixtures/$version/$name.json').readAsStringSync();

  List<Map<String, Object?>> get raw =>
      (jsonDecode(_file('series')) as List<Object?>)
          .cast<Map<String, Object?>>();

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    return switch (request.path) {
      'api/v3/series' => FakeSonarr.body(_file('series')),
      'api/v3/queue' => FakeSonarr.body(_file('queue')),
      _ => FakeSonarr.body('{}', status: 404),
    };
  }
}

DateTime? _date(Object? text) =>
    text is String ? DateTime.parse(text).toUtc() : null;

Map<String, Object?> _stats(Map<String, Object?> record) =>
    record['statistics']! as Map<String, Object?>;

List<int> _order(
  Map<int, LibraryFact?> facts, {
  required bool ascending,
  required Map<int, String> titles,
}) {
  final ids = facts.keys.toList()
    ..sort((a, b) {
      final left = facts[a]?.key;
      final right = facts[b]?.key;
      if (left == null || right == null) {
        if (left == right) return titles[a]!.compareTo(titles[b]!);
        return left == null ? 1 : -1;
      }
      final result = (ascending ? 1 : -1) * Comparable.compare(left, right);
      return result != 0 ? result : titles[a]!.compareTo(titles[b]!);
    });
  return ids;
}

void main() {
  for (final version in _versions) {
    group('Sonarr $version library ordering', () {
      late _Recorded server;
      late LibraryOrdering ordering;
      late Map<int, Series> series;
      late Map<int, Map<String, Object?>> raw;

      const names = LibraryNames(
        profiles: {6: 'HD-1080p', 1: 'Any'},
        tags: {1: 'kids', 2: 'anime'},
      );

      setUp(() async {
        server = _Recorded(version);
        final harness = Harness(server: server);
        ordering = harness.library as LibraryOrdering;
        series = {
          for (final item in await ok(harness.library.list()))
            item.ref.remoteId: item as Series,
        };
        raw = {for (final record in server.raw) record['id']! as int: record};
      });

      test('it offers Sonarr\'s sort keys and quick filters', () {
        expect(ordering.sortFields, [
          'title',
          'monitoredStatus',
          'network',
          'qualityProfile',
          'nextAiring',
          'previousAiring',
          'added',
          'seasons',
          'episodeProgress',
          'episodeCount',
          'latestSeason',
          'path',
          'size',
          'rating',
          'tags',
          'year',
        ]);
        expect(ordering.quickFilters, ['continuing', 'ended', 'missing']);
      });

      test('the series carries what the library reads', () {
        for (final MapEntry(key: id, value: item) in series.entries) {
          final record = raw[id]!;
          final stats = _stats(record);
          expect(item.nextAiring, _date(record['nextAiring']));
          expect(item.previousAiring, _date(record['previousAiring']));
          expect(item.addedAt, _date(record['added']));
          expect(item.network, record['network']);
          expect(item.seasonCount, stats['seasonCount']);
          expect(item.episodeCount, stats['episodeCount']);
          expect(item.episodeFileCount, stats['episodeFileCount']);
          expect(item.totalEpisodeCount, stats['totalEpisodeCount']);
          expect(item.sizeOnDisk, stats['sizeOnDisk']);
          expect(
            item.ratings.single.value,
            (record['ratings']! as Map<String, Object?>)['value'],
          );
          expect(item.path, record['path']);
        }
      });

      test('it offers the filter fields and reads each from the series', () {
        expect(ordering.facetFields, [
          facetNetwork,
          facetGenre,
          facetSeriesType,
          facetLanguage,
          facetStatus,
          facetYear,
          facetCertification,
          facetRootFolder,
          facetReleaseGroup,
          facetSeasonCount,
          facetAdded,
          facetNextAiring,
        ]);
        for (final MapEntry(key: id, value: item) in series.entries) {
          final record = raw[id]!;
          final network = record['network'];
          expect(
            ordering.facet(facetNetwork, item),
            network is String && network.trim().isNotEmpty
                ? {network.trim()}
                : <String>{},
          );
          expect(ordering.facet(facetGenre, item), {
            for (final genre in record['genres']! as List<Object?>) genre,
          });
          expect(ordering.facet(facetSeriesType, item), {record['seriesType']});
          expect(ordering.facet(facetStatus, item), {record['status']});
          final language = record['originalLanguage'];
          expect(
            ordering.facet(facetLanguage, item),
            language is Map<String, Object?> ? {language['name']} : <String>{},
          );
          expect(ordering.facet('unknown', item), isEmpty);
        }
      });

      test('year, certification, root folder, seasons and year added', () {
        for (final MapEntry(key: id, value: item) in series.entries) {
          final record = raw[id]!;
          final certification = record['certification'];
          final path = record['path']! as String;
          expect(ordering.facet(facetYear, item), {'${record['year']}'});
          expect(
            ordering.facet(facetCertification, item),
            certification is String && certification.isNotEmpty
                ? {certification}
                : <String>{},
          );
          expect(ordering.facet(facetRootFolder, item), {
            path.substring(0, path.lastIndexOf('/')),
          });
          expect(ordering.facet(facetSeasonCount, item), {
            '${_stats(record)['seasonCount']}',
          });
          expect(ordering.facet(facetAdded, item), {
            addedBucket(_date(record['added']), DateTime.now())!,
          });
          final next = _date(record['nextAiring']);
          expect(
            ordering.facet(facetNextAiring, item),
            next == null
                ? <String>{}
                : {nextAiringBucket(next, DateTime.now())!},
          );
        }
      });

      test('release groups are read from the statistics of the series', () {
        final found = <String>{};
        for (final MapEntry(key: id, value: item) in series.entries) {
          final groups = {
            for (final group
                in _stats(raw[id]!)['releaseGroups']! as List<Object?>)
              group! as String,
          };
          expect(ordering.facet(facetReleaseGroup, item), groups);
          found.addAll(groups);
        }
        expect(found, isNotEmpty);
        expect(server.requests.map((request) => request.path).toSet(), {
          'api/v3/series',
          'api/v3/queue',
        });
      });

      test('the search reads alternate titles and ids from the series', () {
        for (final MapEntry(key: id, value: item) in series.entries) {
          final record = raw[id]!;
          expect(item.searchTitles, [
            record['title'],
            for (final alternate in record['alternateTitles']! as List<Object?>)
              (alternate! as Map<String, Object?>)['title'],
          ]);
          expect(item.searchIds, [
            if (record['tvdbId'] case final int tvdb when tvdb != 0) '$tvdb',
            if (record['tmdbId'] case final int tmdb when tmdb != 0) '$tmdb',
            if (record['imdbId'] case final String imdb
                when imdb.startsWith('tt'))
              imdb,
          ]);
        }
      });

      test('next and previous airing are dates, or nothing', () {
        for (final MapEntry(key: id, value: item) in series.entries) {
          final record = raw[id]!;
          final next = ordering.fact('nextAiring', item, names);
          final previous = ordering.fact('previousAiring', item, names);
          if (record['nextAiring'] == null) {
            expect(next, isNull);
          } else {
            expect((next! as DateFact).date, _date(record['nextAiring']));
          }
          if (record['previousAiring'] == null) {
            expect(previous, isNull);
          } else {
            expect(
              (previous! as DateFact).date,
              _date(record['previousAiring']),
            );
          }
        }
      });

      test('a series with no next airing is last in both directions', () {
        final titles = {for (final id in series.keys) id: '$id'};
        final facts = {
          for (final MapEntry(key: id, value: item) in series.entries)
            id: ordering.fact('nextAiring', item, names),
        };
        final withNext = [
          for (final MapEntry(key: id, value: fact) in facts.entries)
            if (fact != null) id,
        ];

        for (final ascending in [true, false]) {
          final order = _order(facts, ascending: ascending, titles: titles);
          expect(order.take(withNext.length), unorderedEquals(withNext));
          expect(
            order.skip(withNext.length).toList(),
            (facts.keys.toSet()..removeAll(withNext)).toList()..sort(),
          );
        }
      });

      test('episode progress is the share of the episodes with a file', () {
        for (final MapEntry(key: id, value: item) in series.entries) {
          final stats = _stats(raw[id]!);
          final fact =
              ordering.fact('episodeProgress', item, names)! as ProgressFact;
          expect(fact.files, stats['episodeFileCount']);
          expect(fact.episodes, stats['episodeCount']);
          final episodes = stats['episodeCount']! as int;
          expect(
            fact.percent,
            episodes == 0
                ? 100
                : ((stats['episodeFileCount']! as int) * 100) ~/ episodes,
          );
        }
      });

      test(
        'the series with the most of its episodes comes last by progress',
        () {
          final facts = {
            for (final MapEntry(key: id, value: item) in series.entries)
              id: ordering.fact('episodeProgress', item, names),
          };
          final order = _order(
            facts,
            ascending: true,
            titles: {for (final id in series.keys) id: '$id'},
          );

          final percents = [
            for (final id in order) (facts[id]! as ProgressFact).percent,
          ];
          expect(percents, [...percents]..sort());
        },
      );

      test('seasons, episodes and latest season are counts', () {
        for (final MapEntry(key: id, value: item) in series.entries) {
          final record = raw[id]!;
          final stats = _stats(record);
          expect(
            (ordering.fact('seasons', item, names)! as CountFact).count,
            stats['seasonCount'],
          );
          expect(
            (ordering.fact('episodeCount', item, names)! as CountFact).count,
            stats['totalEpisodeCount'],
          );
          final numbers = [
            for (final season in record['seasons']! as List<Object?>)
              (season! as Map<String, Object?>)['seasonNumber']! as int,
          ];
          expect(
            (ordering.fact('latestSeason', item, names)! as CountFact).count,
            numbers.reduce((a, b) => a > b ? a : b),
          );
        }
      });

      test('network, path and rating are what the server says', () {
        for (final MapEntry(key: id, value: item) in series.entries) {
          final record = raw[id]!;
          final network = ordering.fact('network', item, names);
          if (record['network'] == null) {
            expect(network, isNull);
          } else {
            expect((network! as TextFact).text, record['network']);
          }
          expect(
            (ordering.fact('path', item, names)! as TextFact).text,
            record['path'],
          );
          expect(
            (ordering.fact('rating', item, names)! as RatingFact).value,
            (record['ratings']! as Map<String, Object?>)['value'],
          );
        }
      });

      test('monitored status counts monitored twice and continuing once', () {
        for (final MapEntry(key: id, value: item) in series.entries) {
          final record = raw[id]!;
          final fact = ordering.fact('monitoredStatus', item, names)!;
          expect(
            fact.key,
            (record['monitored'] == true ? 2 : 0) +
                (record['status'] == 'continuing' ? 1 : 0),
          );
        }
      });

      test('profile and tags are read through their names', () {
        for (final MapEntry(key: id, value: item) in series.entries) {
          final record = raw[id]!;
          final profile = ordering.fact('qualityProfile', item, names);
          final tags = ordering.fact('tags', item, names);
          final wanted = names.profiles[record['qualityProfileId']];
          if (wanted == null) {
            expect(profile, isNull);
          } else {
            expect((profile! as TextFact).text, wanted);
          }
          final expected = [
            for (final tag in record['tags']! as List<Object?>)
              ?names.tags[tag],
          ]..sort();
          if (expected.isEmpty) {
            expect(tags, isNull);
          } else {
            expect((tags! as TextFact).text, expected.join(', '));
          }
        }
      });

      test('the quick filters are Sonarr\'s', () {
        for (final MapEntry(key: id, value: item) in series.entries) {
          final record = raw[id]!;
          final stats = _stats(record);
          expect(
            ordering.matches('continuing', item),
            record['status'] == 'continuing',
          );
          expect(ordering.matches('ended', item), record['status'] == 'ended');
          expect(
            ordering.matches('missing', item),
            (stats['episodeCount']! as int) -
                    (stats['episodeFileCount']! as int) >
                0,
          );
        }
      });

      test('reading the ordering is a read of the series only', () {
        expect(server.requests.map((request) => request.method).toSet(), {
          HttpMethod.get,
        });
      });
    });
  }

  test('a season count of zero is a number, a missing one is not', () async {
    final harness = Harness();
    final ordering = harness.library as LibraryOrdering;
    harness.server.series[0]['statistics'] = {
      ...harness.server.series[0]['statistics']! as Map<String, Object?>,
      'seasonCount': 0,
    };
    (harness.server.series[1]['statistics']! as Map<String, Object?>).remove(
      'seasonCount',
    );

    final items = await ok(harness.library.list());
    final first = items.firstWhere((item) => item.ref.remoteId == 1);
    final second = items.firstWhere((item) => item.ref.remoteId == 2);

    expect(
      (ordering.fact('seasons', first, const LibraryNames())! as CountFact)
          .count,
      0,
    );
    expect(ordering.fact('seasons', second, const LibraryNames()), isNull);
  });

  test('a series has every release group of its files', () async {
    final harness = Harness();
    final ordering = harness.library as LibraryOrdering;
    harness.server.series[0]['statistics'] = {
      ...harness.server.series[0]['statistics']! as Map<String, Object?>,
      'releaseGroups': ['NTb', 'FLUX', 'SubsPlease'],
    };

    final items = await ok(harness.library.list());
    final first = items.firstWhere((item) => item.ref.remoteId == 1);

    expect(ordering.facet(facetReleaseGroup, first), {
      'NTb',
      'FLUX',
      'SubsPlease',
    });
  });

  test('a series whose statistics name no release group has none', () async {
    final harness = Harness();
    final ordering = harness.library as LibraryOrdering;
    (harness.server.series[0]['statistics']! as Map<String, Object?>).remove(
      'releaseGroups',
    );

    final items = await ok(harness.library.list());
    final first = items.firstWhere((item) => item.ref.remoteId == 1);

    expect(ordering.facet(facetReleaseGroup, first), isEmpty);
  });

  test('the three recorded versions differ in who is still airing', () async {
    final airing = <String, Set<int>>{};
    for (final version in _versions) {
      final harness = Harness(server: _Recorded(version));
      final ordering = harness.library as LibraryOrdering;
      final items = await ok(harness.library.list());
      airing[version] = {
        for (final item in items)
          if (ordering.matches('continuing', item)) item.ref.remoteId,
      };
    }

    expect(airing['4.0.0.748'], {4});
    expect(airing['4.0.20.3014'], isEmpty);
    expect(airing['5.0.0.3041'], {4});
  });
}
