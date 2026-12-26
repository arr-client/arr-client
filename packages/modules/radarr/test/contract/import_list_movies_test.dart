import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/radarr_module.dart';

import 'library_support.dart';

const _versions = ['5.6.0.8846', '7.0.3.10918'];

const _path = 'api/v3/importlist/movie';

List<Map<String, Object?>> _raw(String version) =>
    (jsonDecode(
              File('test/fixtures/versions/$version/importlist_movie.json')
                  .readAsStringSync(),
            )!
            as List<Object?>)
        .cast<Map<String, Object?>>();

Harness _harness(List<Map<String, Object?>> records) {
  final harness = Harness();
  harness.server.answers[_path] = jsonAnswer(records);
  return harness;
}

ImportListMovies _movies(Harness harness) {
  final lookup = RadarrModule().capability<LookupProvider>(harness.context);
  expect(lookup, isA<ImportListMovies>());
  return lookup! as ImportListMovies;
}

void main() {
  for (final version in _versions) {
    group('Radarr $version', () {
      test(
        'gives each movie with its year, rating and release status',
        () async {
          final raw = _raw(version);
          final shelf = await succeed(
            _movies(_harness(raw)).importListMovies(),
          );

          expect(shelf.movies, hasLength(raw.length));
          expect(shelf.inLibrary, 0);
          final first = shelf.movies.first;
          expect(first.kind, MediaKind.movie);
          expect(first.title, raw.first['title']);
          expect(first.year, raw.first['year']);
          expect(first.externalIds.tmdbId, raw.first['tmdbId']);
          expect(first.facts.movieStatus, MovieStatus.inCinemas);
          expect(first.facts.rating, isNotNull);
          expect(first.images, isNotEmpty);
          expect(first.existingRefs, isEmpty);
          expect(first.sourceByInstance, isEmpty);
          expect({
            for (final movie in shelf.movies) movie.facts.movieStatus,
          }, containsAll([MovieStatus.inCinemas, MovieStatus.released]));
        },
      );

      test('reads importlist/movie once, with no parameter', () async {
        final harness = _harness(_raw(version));

        await succeed(_movies(harness).importListMovies());

        final requests = harness.server.requests;
        expect(requests, hasLength(1));
        expect(requests.single.method, HttpMethod.get);
        expect(requests.single.path, _path);
        expect(requests.single.query, isEmpty);
      });

      test('leaves out what is in the library and counts it', () async {
        final raw = _raw(version);
        raw[0] = {...raw[0], 'isExisting': true};
        raw[1] = {...raw[1], 'id': 9};

        final shelf = await succeed(_movies(_harness(raw)).importListMovies());

        expect(shelf.movies, hasLength(raw.length - 2));
        expect(shelf.inLibrary, 2);
        expect(
          shelf.movies.map((m) => m.externalIds.tmdbId),
          isNot(contains(raw[0]['tmdbId'])),
        );
      });

      test('leaves out an excluded movie', () async {
        final raw = _raw(version);
        raw[0] = {...raw[0], 'isExcluded': true};

        final shelf = await succeed(_movies(_harness(raw)).importListMovies());

        expect(shelf.movies, hasLength(raw.length - 1));
        expect(shelf.inLibrary, 0);
      });
    });
  }

  group('an odd answer', () {
    List<Map<String, Object?>> base() => _raw('7.0.3.10918');

    test('with no movie at all is an empty shelf', () async {
      final shelf = await succeed(
        _movies(_harness(const [])).importListMovies(),
      );

      expect(shelf.movies, isEmpty);
      expect(shelf.inLibrary, 0);
    });

    test('shows a movie that is on two lists once', () async {
      final raw = base();
      final shelf = await succeed(
        _movies(_harness([...raw, raw.first])).importListMovies(),
      );

      expect(shelf.movies, hasLength(raw.length));
    });

    test('leaves out a movie with no TMDb id, which cannot be added', () async {
      final raw = base();
      raw[0] = {...raw[0]}..remove('tmdbId');

      final shelf = await succeed(_movies(_harness(raw)).importListMovies());

      expect(shelf.movies, hasLength(raw.length - 1));
    });

    test('with no rating or year still shows the movie', () async {
      final raw = base();
      raw[0] = {...raw[0]}
        ..remove('ratings')
        ..remove('year');

      final shelf = await succeed(_movies(_harness(raw)).importListMovies());

      expect(shelf.movies.first.facts.rating, isNull);
      expect(shelf.movies.first.year, isNull);
    });

    test('with a status that is new is unknown', () async {
      final raw = base();
      raw[0] = {...raw[0], 'status': 'something-new'};

      final shelf = await succeed(_movies(_harness(raw)).importListMovies());

      expect(shelf.movies.first.facts.movieStatus, MovieStatus.unknown);
    });

    test('with no title is malformed', () async {
      final raw = base();
      raw[0] = {...raw[0]}..remove('title');

      final result = await _movies(_harness(raw)).importListMovies();

      expect((result as Err).error, isA<MalformedResponse>());
    });

    test('that is not a list is malformed', () async {
      final harness = Harness();
      harness.server.answers[_path] = jsonAnswer({'error': 'x'});

      final result = await _movies(harness).importListMovies();

      expect((result as Err).error, isA<MalformedResponse>());
    });

    test('from an unreachable server is unreachable', () async {
      final harness = _harness(const []);
      harness.server.down = failedAnswer(const Unreachable());

      final result = await _movies(harness).importListMovies();

      expect((result as Err).error, isA<Unreachable>());
    });
  });
}
