import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/src/models/collection_gaps.dart';
import 'package:radarr/src/models/collection_record.dart';

import 'library_support.dart';
import 'manage_support.dart';

const _versions = ['5.6.0.8846', '7.0.3.10918'];

Object? _fixture(String version, String name) => jsonDecode(
  File('test/fixtures/versions/$version/$name.json').readAsStringSync(),
);

CollectionMovie _film(
  int tmdbId, {
  bool held = false,
  bool excluded = false,
  int? year,
  MovieStatus status = MovieStatus.released,
  String? title,
}) => CollectionMovie(
  tmdbId: tmdbId,
  title: title ?? 'Film $tmdbId',
  status: status,
  inLibrary: held,
  excluded: excluded,
  year: year,
);

MovieCollection _collection(
  int id,
  String title,
  List<CollectionMovie> movies,
) => MovieCollection(
  id: id,
  tmdbId: id * 10,
  title: title,
  monitored: false,
  searchOnAdd: false,
  movies: movies,
  images: const [],
);

void main() {
  for (final version in _versions) {
    test('Radarr $version: the recorded collection is partly held', () async {
      final harness = ManageHarness();
      harness.radarr.routes['GET collection'] = replyJson(
        _fixture(version, 'collection'),
      );
      final library = harness.library as MovieCollectionGaps;

      final gaps = await succeed(library.unfinishedCollections());

      expect(gaps, hasLength(1));
      expect(gaps.single.held, 2);
      expect(gaps.single.total, 5);
      expect(gaps.single.next.tmdbId, 10193);
      expect(gaps.single.next.year, 2010);
      expect(gaps.single.next.status, MovieStatus.released);
      expect(gaps.single.next.images, isNotEmpty);
      final request = harness.server.requests.single;
      expect(request.method, HttpMethod.get);
      expect(request.path, 'api/v3/collection');
      expect(request.body, isNull);
    });

    test('Radarr $version: a failed read is the failure itself', () async {
      final harness = ManageHarness();
      harness.radarr.down = failedAnswer(const Unreachable());
      final library = harness.library as MovieCollectionGaps;

      expect(
        await failureOf(library.unfinishedCollections()),
        isA<Unreachable>(),
      );
    });
  }

  group('collection gaps', () {
    test('a collection with some movies held and some not is offered', () {
      final gaps = collectionGaps([
        _collection(1, 'Alien', [
          _film(1, held: true),
          _film(2),
          _film(3, held: true),
          _film(4),
        ]),
      ]);

      expect(gaps, hasLength(1));
      expect(gaps.single.collectionTitle, 'Alien');
      expect(gaps.single.collectionTmdbId, 10);
      expect(gaps.single.held, 2);
      expect(gaps.single.total, 4);
    });

    test('a collection that is fully held is not offered', () {
      expect(
        collectionGaps([
          _collection(1, 'Alien', [_film(1, held: true), _film(2, held: true)]),
        ]),
        isEmpty,
      );
    });

    test('a collection with nothing held is not offered', () {
      expect(
        collectionGaps([
          _collection(1, 'Alien', [_film(1), _film(2)]),
        ]),
        isEmpty,
      );
    });

    test('a collection with no movies is not offered', () {
      expect(collectionGaps([_collection(1, 'Bare', const [])]), isEmpty);
      expect(collectionGaps(const []), isEmpty);
    });

    test('a movie on the exclusion list is never the one offered', () {
      final gaps = collectionGaps([
        _collection(1, 'Alien', [
          _film(1, held: true),
          _film(2, excluded: true, year: 1990),
          _film(3, year: 2000),
        ]),
      ]);

      expect(gaps.single.next.tmdbId, 3);
      expect(gaps.single.total, 3);
    });

    test(
      'a collection whose only missing movie is excluded is not offered',
      () {
        expect(
          collectionGaps([
            _collection(1, 'Alien', [
              _film(1, held: true),
              _film(2, excluded: true),
            ]),
          ]),
          isEmpty,
        );
      },
    );

    test('a held movie is never the one offered', () {
      final gaps = collectionGaps([
        _collection(1, 'Alien', [
          _film(1, held: true, year: 1979),
          _film(2, year: 1986),
        ]),
      ]);

      expect(gaps.single.next.tmdbId, 2);
    });

    test('the earliest missing movie is the one offered, undated last', () {
      final gaps = collectionGaps([
        _collection(1, 'Alien', [
          _film(1, held: true),
          _film(3),
          _film(2, year: 2012),
          _film(5, year: 1992),
          _film(4, year: 1992),
          _film(6),
        ]),
      ]);

      expect(gaps.single.next.tmdbId, 4);
    });

    test('movies with no year are told apart by their id', () {
      final gaps = collectionGaps([
        _collection(1, 'Alien', [_film(1, held: true), _film(9), _film(7)]),
      ]);

      expect(gaps.single.next.tmdbId, 7);
    });

    test('collections with more held movies come first, ties by name', () {
      final gaps = collectionGaps([
        _collection(1, 'Zed', [_film(1, held: true), _film(2)]),
        _collection(2, 'Bond', [
          _film(3, held: true),
          _film(4, held: true),
          _film(5),
        ]),
        _collection(3, 'Apex', [_film(6, held: true), _film(7)]),
      ]);

      expect(gaps.map((gap) => gap.collectionTitle), ['Bond', 'Apex', 'Zed']);
    });

    test('names that differ only in case are ordered without regard to it', () {
      final gaps = collectionGaps([
        _collection(1, 'Bond', [_film(1, held: true), _film(2)]),
        _collection(2, 'apex', [_film(3, held: true), _film(4)]),
      ]);

      expect(gaps.map((gap) => gap.collectionTitle), ['apex', 'Bond']);
    });

    test('collections of the same name and count are ordered by id', () {
      final gaps = collectionGaps([
        _collection(5, 'Alien', [_film(1, held: true), _film(2)]),
        _collection(3, 'Alien', [_film(3, held: true), _film(4)]),
        _collection(4, 'alien', [_film(5, held: true), _film(6)]),
      ]);

      expect(gaps.map((gap) => gap.collectionTmdbId), [30, 40, 50]);
    });

    test('at most twenty collections are offered, the fullest first', () {
      final gaps = collectionGaps([
        for (var n = 1; n <= 25; n++)
          _collection(n, 'Series $n', [
            for (var held = 0; held < n; held++)
              _film(n * 100 + held, held: true),
            _film(n * 100 + 99),
          ]),
      ]);

      expect(gaps, hasLength(20));
      expect(gaps.first.held, 25);
      expect(gaps.last.held, 6);
    });

    test('an unreleased movie keeps its status for the caption', () {
      final gaps = collectionGaps([
        _collection(1, 'Alien', [
          _film(1, held: true),
          _film(2, status: MovieStatus.announced, year: 2027),
        ]),
      ]);

      expect(gaps.single.next.status, MovieStatus.announced);
      expect(gaps.single.next.year, 2027);
    });
  });
}
