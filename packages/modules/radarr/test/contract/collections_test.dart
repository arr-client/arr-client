import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/src/adapters/collections.dart';
import 'package:radarr/src/adapters/files.dart';
import 'package:radarr/src/api/radarr_api.dart';
import 'package:radarr/src/models/collection_record.dart';

import 'library_support.dart';
import 'manage_support.dart';

const _versions = ['5.6.0.8846', '7.0.3.10918'];

Object? _fixture(String version, String name) => jsonDecode(
  File('test/fixtures/versions/$version/$name.json').readAsStringSync(),
);

List<Map<String, Object?>> _list(String version, String name) =>
    (_fixture(version, name)! as List<Object?>).cast<Map<String, Object?>>();

RadarrCollections _collections(ManageHarness harness) =>
    RadarrCollections(RadarrApi(harness.context));

RadarrFiles _files(ManageHarness harness) =>
    RadarrFiles(RadarrApi(harness.context), instanceId);

ManageHarness _serving(String version) {
  final harness = ManageHarness();
  harness.radarr.routes['GET collection'] = replyJson(
    _fixture(version, 'collection'),
  );
  harness.radarr.routes['PUT collection'] = replyJson(
    _fixture(version, 'collection_monitored'),
    status: version == '5.6.0.8846' ? 202 : 200,
  );
  harness.radarr.routes['POST command'] = replyJson(
    _fixture(version, 'command_refresh_collections'),
    status: 201,
  );
  harness.radarr.routes['GET extrafile'] = replyJson(
    _fixture(version, 'extrafile'),
  );
  return harness;
}

MovieCollection _monitored({int id = 1, bool monitored = true}) =>
    MovieCollection(
      id: id,
      tmdbId: 10,
      title: 'A collection',
      monitored: monitored,
      searchOnAdd: false,
      movies: const [],
      images: const [],
    );

void main() {
  for (final version in _versions) {
    group('collections of Radarr $version', () {
      test('read every collection with its movies', () async {
        final harness = _serving(version);
        final wire = _list(version, 'collection');

        final read = await succeed(_collections(harness).collections());

        expect(read, hasLength(wire.length));
        final first = read.first;
        expect(first.id, wire.first['id']);
        expect(first.tmdbId, wire.first['tmdbId']);
        expect(first.title, wire.first['title']);
        expect(first.monitored, wire.first['monitored']);
        expect(first.searchOnAdd, wire.first['searchOnAdd']);
        expect(first.movies, hasLength((wire.first['movies']! as List).length));
        expect(first.images.map((image) => image.type), [
          MediaImageType.poster,
          MediaImageType.fanart,
        ]);
        expect(first.images.first.remoteUrl, isNotNull);
        expect(first.images.first.instancePath, isNull);
        final request = harness.server.requests.single;
        expect(request.method, HttpMethod.get);
        expect(request.path, 'api/v3/collection');
        expect(request.query, isEmpty);
        expect(request.body, isNull);
      });

      test('count the missing movies as the server does', () async {
        final harness = _serving(version);
        final wire = _list(version, 'collection').first;

        final read = (await succeed(_collections(harness).collections())).first;

        expect(read.missing, hasLength(wire['missingMovies']! as int));
        expect(read.inLibrary + read.missing.length, read.movies.length);
        expect(
          read.movies.where((movie) => movie.inLibrary).map((m) => m.tmdbId),
          [
            for (final movie in wire['movies']! as List<Object?>)
              if ((movie! as Map<String, Object?>)['isExisting'] == true)
                (movie as Map<String, Object?>)['tmdbId'],
          ],
        );
      });

      test('read a movie with its year, runtime and status', () async {
        final harness = _serving(version);

        final movie = (await succeed(_collections(harness).collections()))
            .first
            .movies
            .first;

        expect(movie.year, 1995);
        expect(movie.runtimeMinutes, 81);
        expect(movie.status, MovieStatus.released);
        expect(movie.inLibrary, isTrue);
        expect(movie.excluded, isFalse);
      });

      test(
        'find a movie of the library by its TMDB id with one read',
        () async {
          final harness = _serving(version);
          harness.radarr.routes['GET movie'] = replyJson(
            _fixture(version, 'movie'),
          );

          final id = await succeed(_collections(harness).libraryMovieId(862));

          expect(id, 8);
          final sent = harness.radarr.requests.single;
          expect(sent.method, HttpMethod.get);
          expect(sent.path, 'api/v3/movie');
          expect(sent.query, isEmpty);
        },
      );

      test('say not found when the library lacks the movie', () async {
        final harness = _serving(version);
        harness.radarr.routes['GET movie'] = replyJson(
          _fixture(version, 'movie'),
        );

        final read = await _collections(harness).libraryMovieId(1);

        expect(read, isA<Err<int, ServiceFailure>>());
        expect((read as Err<int, ServiceFailure>).error, isA<NotFound>());
      });

      test('read the state after the missing movies were added', () async {
        final harness = ManageHarness();
        harness.radarr.routes['GET collection'] = replyJson(
          _fixture(version, 'collection_after_add'),
        );

        final read = (await succeed(_collections(harness).collections())).first;

        expect(read.monitored, isTrue);
        expect(read.missing, isEmpty);
        expect(read.inLibrary, read.movies.length);
      });

      test('monitor one collection with one request', () async {
        final harness = _serving(version);

        await succeed(_collections(harness).setMonitored(1, monitored: true));

        expect(harness.sent, ['PUT collection']);
        expect(harness.server.requests.single.query, isEmpty);
        expect(sentBody(harness.server.requests.single), {
          'collectionIds': [1],
          'monitored': true,
        });
      });

      test('stop monitoring one collection', () async {
        final harness = _serving(version);

        await succeed(_collections(harness).setMonitored(3, monitored: false));

        expect(sentBody(harness.server.requests.single), {
          'collectionIds': [3],
          'monitored': false,
        });
      });

      test('add the missing movies with RefreshCollections', () async {
        final harness = _serving(version);

        final command = await succeed(
          _collections(harness).addMissing(_monitored(id: 2)),
        );

        expect(harness.sent, ['POST command']);
        expect(sentBody(harness.server.requests.single), {
          'name': 'RefreshCollections',
          'collectionIds': [2],
        });
        final accepted =
            _fixture(version, 'command_refresh_collections')!
                as Map<String, Object?>;
        expect(command.id, accepted['id']);
        expect(command.name, 'RefreshCollections');
        expect(command.outcome, CommandOutcome.pending);
      });

      test('read the extra files of a movie, and only read them', () async {
        final harness = _serving(version);
        final wire = _list(version, 'extrafile');

        final read = await succeed(_files(harness).extraFiles(movieRef(1)));

        expect(read.map((file) => file.id), wire.map((file) => file['id']));
        expect(
          read.map((file) => file.name),
          wire.map((file) => file['relativePath']),
        );
        expect(read.map((file) => file.extension), ['.txt', '.srt', '.srt']);
        expect(read.every((file) => file.languages.isEmpty), isTrue);
        final request = harness.server.requests.single;
        expect(request.method, HttpMethod.get);
        expect(request.path, 'api/v3/extrafile');
        expect(request.query, {
          'movieId': ['1'],
        });
        expect(request.body, isNull);
      });

      test('read a movie with no extra files as an empty list', () async {
        final harness = _serving(version);
        harness.radarr.routes['GET extrafile'] = replyJson(
          _fixture(version, 'extrafile_none'),
        );

        expect(await succeed(_files(harness).extraFiles(movieRef(2))), isEmpty);
      });
    });
  }

  test('the library adapter gives the route of the collections screen', () {
    final library = ManageHarness().library;

    expect(library, isA<MovieCollectionsEntry>());
    expect(
      (library as MovieCollectionsEntry).collectionsRoute.location,
      '/instances/$instanceId/radarr/collections',
    );
  });

  group('collections', () {
    test('refuse a collection without an id, a title or a TMDb id', () async {
      for (final field in ['id', 'title', 'tmdbId']) {
        final row = {..._list(_versions.last, 'collection').first}
          ..remove(field);
        final harness = ManageHarness();
        harness.radarr.routes['GET collection'] = replyJson([row]);

        expect(
          await failureOf(_collections(harness).collections()),
          isA<MalformedResponse>(),
          reason: field,
        );
      }
    });

    test('refuse an answer that is not a list', () async {
      final harness = ManageHarness();
      harness.radarr.routes['GET collection'] = replyJson({'a': 1});

      expect(
        await failureOf(_collections(harness).collections()),
        isA<MalformedResponse>(),
      );
    });

    test('read a collection that has no movies, no artwork, no text', () async {
      final harness = ManageHarness();
      harness.radarr.routes['GET collection'] = replyJson([
        {'id': 4, 'tmdbId': 9, 'title': 'Bare'},
      ]);

      final read = (await succeed(_collections(harness).collections())).single;

      expect(read.movies, isEmpty);
      expect(read.images, isEmpty);
      expect(read.overview, isNull);
      expect(read.monitored, isFalse);
    });

    test('count a movie on the exclusion list as not missing', () async {
      final row = _list(_versions.last, 'collection').first;
      final movies = (row['movies']! as List<Object?>)
          .cast<Map<String, Object?>>();
      final changed = {
        ...row,
        'movies': [
          for (final movie in movies)
            if (movie['isExisting'] == false)
              {...movie, 'isExcluded': true}
            else
              movie,
        ],
      };
      final harness = ManageHarness();
      harness.radarr.routes['GET collection'] = replyJson([changed]);

      final read = (await succeed(_collections(harness).collections())).first;

      expect(read.missing, isEmpty);
    });

    test('give a movie of an unknown status the unknown status', () async {
      final row = _list(_versions.last, 'collection').first;
      final movies = (row['movies']! as List<Object?>)
          .cast<Map<String, Object?>>();
      final harness = ManageHarness();
      harness.radarr.routes['GET collection'] = replyJson([
        {
          ...row,
          'movies': [
            {...movies.first, 'status': 'someFutureStatus', 'runtime': 0},
          ],
        },
      ]);

      final movie = (await succeed(_collections(harness).collections()))
          .first
          .movies
          .single;

      expect(movie.status, MovieStatus.unknown);
      expect(movie.runtimeMinutes, isNull);
    });

    test('does not ask to add the movies of a collection not monitored', () {
      final harness = _serving(_versions.last);

      expect(
        () => _collections(harness).addMissing(_monitored(monitored: false)),
        throwsStateError,
      );
      expect(harness.server.requests, isEmpty);
    });

    test('does not send an id that is not one', () {
      final harness = _serving(_versions.last);

      expect(
        () => _collections(harness).setMonitored(0, monitored: true),
        throwsArgumentError,
      );
      expect(
        () => _collections(harness).addMissing(_monitored(id: 0)),
        throwsArgumentError,
      );
      expect(harness.server.requests, isEmpty);
    });

    for (final (failure, status) in writeFailures) {
      test(
        'reports ${failure.runtimeType} of a monitor write as it is',
        () async {
          final harness = ManageHarness();
          harness.radarr.down = failedAnswer(failure, status: status);

          expect(
            await failureOf(
              _collections(harness).setMonitored(1, monitored: true),
            ),
            isA<ServiceFailure>().having(
              (f) => f.runtimeType,
              'type',
              failure.runtimeType,
            ),
          );
        },
      );
    }

    test('refuse extra files of a series or of another instance', () {
      final harness = _serving(_versions.last);

      for (final ref in foreignRefs.values) {
        expect(() => _files(harness).extraFiles(ref), throwsArgumentError);
      }
      expect(harness.server.requests, isEmpty);
    });

    test(
      'read the languages of an extra file when the server names them',
      () async {
        final row = _list(_versions.last, 'extrafile').first;
        final harness = ManageHarness();
        harness.radarr.routes['GET extrafile'] = replyJson([
          {
            ...row,
            'languageTags': ['en', '', 3, 'fr'],
          },
        ]);

        final read = await succeed(_files(harness).extraFiles(movieRef(1)));

        expect(read.single.languages, ['en', 'fr']);
      },
    );

    test('refuse an extra file without an id or a name', () async {
      for (final field in ['id', 'relativePath']) {
        final row = {..._list(_versions.last, 'extrafile').first}
          ..remove(field);
        final harness = ManageHarness();
        harness.radarr.routes['GET extrafile'] = replyJson([row]);

        expect(
          await failureOf(_files(harness).extraFiles(movieRef(1))),
          isA<MalformedResponse>(),
          reason: field,
        );
      }
    });
  });
}
