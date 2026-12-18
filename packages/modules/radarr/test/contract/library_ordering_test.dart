import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/src/models/movie_record.dart';

import 'library_support.dart';

const _versions = ['5.6.0.8846', '7.0.3.10918'];

class _Recorded extends FakeRadarr {
  _Recorded(String version) {
    movies = records(
      jsonDecode(
        File('test/fixtures/versions/$version/movie.json').readAsStringSync(),
      ),
    );
  }
}

DateTime? _date(Object? text) =>
    text is String ? DateTime.parse(text).toUtc() : null;

String? _text(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;

double? _rating(Map<String, Object?> record) {
  final ratings = record['ratings']! as Map<String, Object?>;
  for (final rating in ratings.values) {
    final value = (rating! as Map<String, Object?>)['value']! as num;
    if (value > 0) return value.toDouble();
  }
  return null;
}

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
    group('Radarr $version library ordering', () {
      late _Recorded server;
      late LibraryOrdering ordering;
      late Map<int, Movie> movies;
      late Map<int, Map<String, Object?>> raw;

      const names = LibraryNames(
        profiles: {6: 'HD-1080p', 1: 'Any'},
        tags: {1: 'kids', 2: 'classic'},
      );

      LibraryFact? fact(String field, int id) =>
          ordering.fact(field, movies[id]!, names);

      setUp(() async {
        server = _Recorded(version);
        final harness = Harness(server);
        ordering = harness.library as LibraryOrdering;
        movies = byId(await succeed(harness.library.list()));
        raw = {
          for (final record in server.movies) record['id']! as int: record,
        };
      });

      test('it offers the movie sort keys, quick filters and facets', () {
        expect(ordering.sortFields, [
          'title',
          'monitoredStatus',
          'added',
          'year',
          'size',
          'rating',
          'runtime',
          'inCinemas',
          'digitalRelease',
          'physicalRelease',
          'qualityProfile',
          'tags',
          'path',
        ]);
        expect(ordering.quickFilters, [
          'missing',
          'downloaded',
          'belowCutoff',
          'released',
          'wanted',
        ]);
        expect(ordering.facetFields, [
          facetGenre,
          facetStudio,
          facetCertification,
          facetLanguage,
          facetMovieStatus,
          facetCollection,
          facetYear,
          facetRootFolder,
          facetAdded,
        ]);
      });

      test('year, root folder and year added are facets of the movie', () {
        for (final MapEntry(key: id, value: movie) in movies.entries) {
          final record = raw[id]!;
          final path = record['path']! as String;
          expect(ordering.facet(facetYear, movie), {'${record['year']}'});
          expect(ordering.facet(facetRootFolder, movie), {
            path.substring(0, path.lastIndexOf('/')),
          });
          expect(ordering.facet(facetAdded, movie), {
            addedBucket(_date(record['added']), DateTime.now())!,
          });
        }
      });

      test('the search reads alternate titles and ids from the movie', () {
        for (final MapEntry(key: id, value: movie) in movies.entries) {
          final record = raw[id]!;
          expect(movie.searchTitles, [
            record['title'],
            for (final alternate in record['alternateTitles']! as List<Object?>)
              (alternate! as Map<String, Object?>)['title'],
          ]);
          expect(movie.searchIds, [
            if (record['tmdbId'] case final int tmdb when tmdb > 0) '$tmdb',
            if (record['imdbId'] case final String imdb
                when imdb.startsWith('tt'))
              imdb,
          ]);
        }
      });

      test('the movie carries what the library reads', () {
        for (final MapEntry(key: id, value: movie) in movies.entries) {
          final record = raw[id]!;
          expect(movie.inCinemas, _date(record['inCinemas']));
          expect(movie.digitalRelease, _date(record['digitalRelease']));
          expect(movie.physicalRelease, _date(record['physicalRelease']));
          expect(movie.hasFile, record['hasFile']);
          expect(movie.available, record['isAvailable']);
          expect(movie.studio, _text(record['studio']));
          expect(movie.certification, _text(record['certification']));
          final language = record['originalLanguage'];
          expect(
            movie.originalLanguage,
            language is Map<String, Object?> ? language['name'] : null,
          );
          final collection = record['collection'];
          expect(
            movie.collection,
            collection is Map<String, Object?> ? collection['title'] : null,
          );
          expect(movie.status.name, record['status']);
        }
      });

      test('runtime, year, size and added are what the server says', () {
        for (final MapEntry(key: id, value: movie) in movies.entries) {
          final record = raw[id]!;
          final runtime = fact('runtime', id);
          if (record['runtime'] == 0) {
            expect(runtime, isNull);
          } else {
            expect((runtime! as CountFact).count, record['runtime']);
          }
          expect(movie.year, record['year']);
          expect(movie.sizeOnDisk, record['sizeOnDisk']);
          expect(movie.addedAt, _date(record['added']));
        }
      });

      test('the three release dates are dates, or nothing', () {
        const fields = {
          'inCinemas': 'inCinemas',
          'digitalRelease': 'digitalRelease',
          'physicalRelease': 'physicalRelease',
        };
        for (final MapEntry(key: id) in movies.entries) {
          for (final MapEntry(key: field, value: name) in fields.entries) {
            final value = fact(field, id);
            final expected = _date(raw[id]![name]);
            if (expected == null) {
              expect(value, isNull, reason: '$field of $id');
            } else {
              expect((value! as DateFact).date, expected);
            }
          }
        }
      });

      test('a movie without a date is last in both directions', () {
        for (final field in [
          'inCinemas',
          'digitalRelease',
          'physicalRelease',
        ]) {
          final titles = {for (final id in movies.keys) id: '$id'};
          final facts = {for (final id in movies.keys) id: fact(field, id)};
          final present = [
            for (final MapEntry(key: id, value: value) in facts.entries)
              if (value != null) id,
          ];
          for (final ascending in [true, false]) {
            final order = _order(facts, ascending: ascending, titles: titles);
            expect(order.take(present.length), unorderedEquals(present));
            expect(
              order.skip(present.length).every((id) => facts[id] == null),
              isTrue,
            );
          }
        }
      });

      test('a rating of nothing is no rating', () {
        for (final MapEntry(key: id) in movies.entries) {
          final expected = _rating(raw[id]!);
          final value = fact('rating', id);
          if (expected == null) {
            expect(value, isNull, reason: 'rating of $id');
          } else {
            expect((value! as RatingFact).value, expected);
          }
        }
      });

      test('path is what the server says and is never changed', () {
        for (final MapEntry(key: id) in movies.entries) {
          expect((fact('path', id)! as TextFact).text, raw[id]!['path']);
        }
      });

      test('monitored status orders monitored first, then by release', () {
        for (final MapEntry(key: id) in movies.entries) {
          final value = fact('monitoredStatus', id)! as MovieStatusFact;
          expect(value.monitored, raw[id]!['monitored'] == true);
          expect(value.status.name, raw[id]!['status']);
        }
        final unmonitored = MovieStatusFact(
          monitored: false,
          status: MovieStatus.released,
        );
        final monitored = MovieStatusFact(
          monitored: true,
          status: MovieStatus.announced,
        );
        expect(Comparable.compare(unmonitored.key, monitored.key), lessThan(0));
        expect(
          Comparable.compare(
            MovieStatusFact(monitored: true, status: MovieStatus.released).key,
            monitored.key,
          ),
          greaterThan(0),
        );
      });

      test('the status order is explicit, not the order of the enum', () {
        MovieStatusFact fact(MovieStatus status, {bool monitored = true}) =>
            MovieStatusFact(monitored: monitored, status: status);
        final ascending = [
          MovieStatus.unknown,
          MovieStatus.deleted,
          MovieStatus.tba,
          MovieStatus.announced,
          MovieStatus.inCinemas,
          MovieStatus.released,
        ];
        final keys = [for (final status in ascending) fact(status).key];

        expect(keys, [...keys]..sort());
        expect(keys.toSet().length, ascending.length);
        expect(
          fact(MovieStatus.released, monitored: false).key,
          lessThan(fact(MovieStatus.unknown).key as int),
        );
      });

      test('profile and tags are read through their names', () {
        for (final MapEntry(key: id) in movies.entries) {
          final record = raw[id]!;
          final profile = fact('qualityProfile', id);
          final tags = fact('tags', id);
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

      test('the quick filters are the movie ones', () {
        for (final MapEntry(key: id, value: movie) in movies.entries) {
          final record = raw[id]!;
          final hasFile = record['hasFile'] == true;
          final monitored = record['monitored'] == true;
          final available = record['isAvailable'] != false;
          expect(ordering.matches('downloaded', movie), hasFile);
          expect(ordering.matches('released', movie), available);
          expect(ordering.matches('wanted', movie), monitored && !hasFile);
          expect(
            ordering.matches('missing', movie),
            monitored && available && !hasFile,
          );
          expect(
            ordering.matches('missing', movie),
            movie.state == ItemState.missing,
          );
          expect(ordering.matches('unknown', movie), isTrue);
        }
      });

      test('below cutoff is a monitored movie whose file the server says '
          'is below it', () {
        final below = {
          for (final MapEntry(key: id, value: movie) in movies.entries)
            if (ordering.matches('belowCutoff', movie)) id,
        };
        final recorded = {
          for (final MapEntry(key: id, value: record) in raw.entries)
            if (record['monitored'] == true &&
                record['hasFile'] == true &&
                (record['movieFile'] as Map?)?['qualityCutoffNotMet'] == true)
              id,
        };

        expect(below, isNotEmpty);
        expect(below, recorded);
        expect(below.length, lessThan(movies.length));
        for (final id in below) {
          expect(movies[id]!.belowCutoff, isTrue);
          expect(ordering.matches('downloaded', movies[id]!), isTrue);
        }
      });

      test('a movie that is not monitored, or has no file, or whose file '
          'meets the cutoff, is not below it', () {
        final record = raw.values.firstWhere(
          (record) => record['movieFile'] != null,
        );
        Movie read(Map<String, Object?> changes) => readMovie(
          {...record, ...changes},
          instanceId: 'radarr-1',
          state: ItemState.downloaded,
        );
        final file = record['movieFile']! as Map<String, Object?>;

        bool filtered(Map<String, Object?> changes) =>
            ordering.matches('belowCutoff', read(changes));

        expect(filtered({}), isTrue);
        expect(filtered({'monitored': false}), isFalse);
        expect(filtered({'hasFile': false}), isFalse);
        expect(
          filtered({
            'movieFile': {...file, 'qualityCutoffNotMet': false},
          }),
          isFalse,
        );
        expect(read({}).belowCutoff, isTrue);
        expect(read({'monitored': false}).belowCutoff, isFalse);
        expect(read({'hasFile': false}).belowCutoff, isFalse);
        expect(read({'movieFile': null}).belowCutoff, isFalse);
        expect(
          read({
            'movieFile': {...file, 'qualityCutoffNotMet': false},
          }).belowCutoff,
          isFalse,
        );
        expect(
          read({
            'movieFile': {...file}..remove('qualityCutoffNotMet'),
          }).belowCutoff,
          isFalse,
        );
      });

      test(
        'an unmonitored movie that is out and has no file is not missing',
        () {
          final found = movies.values.where(
            (movie) =>
                !movie.monitored && movie.available == true && !movie.hasFile,
          );
          expect(found, isNotEmpty);
          for (final movie in found) {
            expect(ordering.matches('missing', movie), isFalse);
            expect(ordering.matches('wanted', movie), isFalse);
            expect(ordering.matches('released', movie), isTrue);
            expect(movie.state, ItemState.unmonitored);
          }
        },
      );

      test('a movie that does not say it is available counts as released', () {
        final movie = movies.values.firstWhere(
          (movie) => movie.monitored && !movie.hasFile,
        );
        final record = {...raw[movie.ref.remoteId]!}..remove('isAvailable');
        final read = readMovie(
          record,
          instanceId: 'i1',
          state: movieState(record, queue: QueueEffect.none),
        );

        expect(read.available, isNull);
        expect(ordering.matches('released', read), isTrue);
        expect(ordering.matches('missing', read), isTrue);
        expect(read.state, ItemState.missing);
      });

      test('a filter tells the movies it keeps from the ones it drops', () {
        for (final filter in ['missing', 'downloaded', 'released', 'wanted']) {
          final kept = [
            for (final movie in movies.values)
              if (ordering.matches(filter, movie)) movie,
          ];
          expect(kept, isNotEmpty, reason: filter);
        }
        expect(
          [
            for (final movie in movies.values)
              if (ordering.matches('released', movie)) movie,
          ].length,
          lessThan(movies.length),
        );
      });

      test('the facets are read from the movie', () {
        for (final MapEntry(key: id, value: movie) in movies.entries) {
          final record = raw[id]!;
          expect(ordering.facet(facetGenre, movie), {
            for (final genre in record['genres']! as List<Object?>) genre,
          });
          expect(ordering.facet(facetStudio, movie), {
            ?_text(record['studio']),
          });
          expect(ordering.facet(facetCertification, movie), {
            ?_text(record['certification']),
          });
          final language = record['originalLanguage'];
          expect(
            ordering.facet(facetLanguage, movie),
            language is Map<String, Object?> ? {language['name']} : <String>{},
          );
          expect(ordering.facet(facetMovieStatus, movie), {record['status']});
          final collection = record['collection'];
          expect(
            ordering.facet(facetCollection, movie),
            collection is Map<String, Object?>
                ? {collection['title']}
                : <String>{},
          );
          expect(ordering.facet('unknown', movie), isEmpty);
        }
      });

      test('a movie with no collection or certification has no value', () {
        final noCollection = movies.values.where((m) => m.collection == null);
        final noCertification = movies.values.where(
          (m) => m.certification == null,
        );
        expect(noCollection, isNotEmpty);
        for (final movie in noCollection) {
          expect(ordering.facet(facetCollection, movie), isEmpty);
        }
        for (final movie in noCertification) {
          expect(ordering.facet(facetCertification, movie), isEmpty);
        }
      });

      test('reading the ordering sends no request', () {
        final before = server.requests.length;
        for (final id in movies.keys) {
          for (final field in ordering.sortFields) {
            fact(field, id);
          }
          for (final field in ordering.facetFields) {
            ordering.facet(field, movies[id]!);
          }
          for (final filter in ordering.quickFilters) {
            ordering.matches(filter, movies[id]!);
          }
        }

        expect(server.requests.length, before);
        expect(
          server.requests
              .where((request) => request.path == 'api/v3/movie')
              .length,
          1,
        );
        expect(server.requests.map((request) => request.method).toSet(), {
          HttpMethod.get,
        });
      });
    });
  }
}
