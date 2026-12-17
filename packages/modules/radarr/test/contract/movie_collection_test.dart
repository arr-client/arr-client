import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/src/adapters/collections.dart';
import 'package:radarr/src/api/radarr_api.dart';
import 'package:radarr/src/models/movie_record.dart';

import 'library_support.dart';
import 'manage_support.dart';

const _versions = ['5.6.0.8846', '7.0.3.10918'];

Object? _fixture(String version, String name) => jsonDecode(
  File('test/fixtures/versions/$version/$name.json').readAsStringSync(),
);

List<Map<String, Object?>> _list(String version, String name) =>
    (_fixture(version, name)! as List<Object?>).cast<Map<String, Object?>>();

Movie _movie(String version, int id) => readMovie(
  _list(version, 'movie').singleWhere((record) => record['id'] == id),
  instanceId: instanceId,
  state: ItemState.missing,
);

void main() {
  for (final version in _versions) {
    group('the collection of a movie of Radarr $version', () {
      test('is named by its title and its TMDB id on the movie', () {
        final movie = _movie(version, 8);

        expect(movie.collection, isNotNull);
        expect(movie.collectionTmdbId, 10194);
      });

      test('is the collection the collection read lists for that id', () async {
        final harness = ManageHarness();
        harness.radarr.routes['GET collection'] = replyJson(
          _fixture(version, 'collection'),
        );
        final movie = _movie(version, 8);

        final read = await succeed(
          RadarrCollections(RadarrApi(harness.context)).collections(),
        );

        final matching = read.where(
          (collection) => collection.tmdbId == movie.collectionTmdbId,
        );
        expect(matching, hasLength(1));
        expect(
          matching.single.movies.map((entry) => entry.tmdbId),
          contains(movie.ids.tmdb),
        );
        final request = harness.radarr.requests.single;
        expect(request.method, HttpMethod.get);
        expect(request.path, 'api/v3/collection');
        expect(request.query, isEmpty);
        expect(request.body, isNull);
      });

      test('gives every movie of the strip its own poster', () async {
        final harness = ManageHarness();
        harness.radarr.routes['GET collection'] = replyJson(
          _fixture(version, 'collection'),
        );
        final wire =
            (_list(version, 'collection').first['movies']! as List<Object?>)
                .cast<Map<String, Object?>>();

        final read = (await succeed(
          RadarrCollections(RadarrApi(harness.context)).collections(),
        )).first;

        expect(read.movies, hasLength(wire.length));
        for (final (index, movie) in read.movies.indexed) {
          final poster = (wire[index]['images']! as List<Object?>)
              .cast<Map<String, Object?>>()
              .singleWhere((image) => image['coverType'] == 'poster');
          expect(movie.tmdbId, wire[index]['tmdbId']);
          expect(
            movie.images
                .singleWhere((image) => image.type == MediaImageType.poster)
                .remoteUrl,
            Uri.parse(poster['remoteUrl']! as String),
            reason: 'movie ${movie.tmdbId}',
          );
        }
      });

      test('a movie without a collection has no id to match', () {
        expect(_movie(version, 1).collectionTmdbId, isNull);
        expect(_movie(version, 1).collection, isNull);
      });
    });
  }
}
