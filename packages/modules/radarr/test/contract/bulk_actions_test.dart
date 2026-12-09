import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'library_support.dart';
import 'manage_support.dart';

const _versions = ['5.6.0.8846', '7.0.3.10918'];

String _fixture(String version, String name) =>
    File('test/fixtures/versions/$version/$name.json').readAsStringSync();

LibraryBulk _bulk(ManageHarness harness) => harness.library as LibraryBulk;

final _two = [movieRef(1), movieRef(2)];

Future<ManageHarness> _harness() async {
  final harness = ManageHarness();
  for (final id in [1, 2, 3]) {
    await harness.cache.put(
      CacheEntry(
        instanceId: instanceId,
        kind: MediaKind.movie,
        remoteId: id,
        sortTitle: 'movie $id',
        state: ItemState.downloaded,
        monitored: true,
        qualityProfileId: 1,
        tagIds: const [],
        addedAt: DateTime.utc(2026),
        rawJson: '{"id": $id, "title": "Movie $id"}',
        fetchedAt: DateTime.utc(2026),
      ),
    );
  }
  return harness;
}

Iterable<int> _cached(ManageHarness harness) =>
    harness.cache.entries.values.map((entry) => entry.remoteId);

Future<ManageHarness> _answering(
  String route,
  String version,
  String fixture,
  int status,
) async {
  final harness = await _harness();
  harness.radarr.routes[route] = reply(
    _fixture(version, fixture),
    status: status,
  );
  return harness;
}

Object? _body(ManageHarness harness) =>
    sentBody(harness.server.requests.single);

void main() {
  test('the Radarr library offers the bulk actions', () async {
    expect((await _harness()).library, isA<LibraryBulk>());
  });

  test('offers monitored and not monitored, with words', () async {
    final options = _bulk(await _harness()).bulkMonitorOptions;

    expect(
      [for (final option in options) option.id],
      ['monitored', 'unmonitored'],
    );
    for (final option in options) {
      expect(option.description, isNotNull);
    }
  });

  for (final version in _versions) {
    final editor = version.startsWith('5.') ? 202 : 200;
    group('Radarr $version bulk monitoring', () {
      for (final (option, monitored) in [
        ('monitored', true),
        ('unmonitored', false),
      ]) {
        test('sends $option for every movie in one request', () async {
          final harness = await _answering(
            'PUT movie/editor',
            version,
            'editor_unmonitor',
            editor,
          );

          await succeed(_bulk(harness).bulkMonitoring(_two, option));

          expect(harness.sent, ['PUT movie/editor']);
          expect(harness.server.requests.single.query, isEmpty);
          expect(_body(harness), {
            'movieIds': [1, 2],
            'monitored': monitored,
          });
        });
      }

      test('sends nothing for no movie, an unknown option or a foreign '
          'title', () async {
        final harness = await _harness();

        expect(
          await failureOf(_bulk(harness).bulkMonitoring([], 'monitored')),
          isA<Validation>(),
        );
        expect(
          () => _bulk(harness).bulkMonitoring(_two, 'all'),
          throwsArgumentError,
        );
        for (final ref in foreignRefs.values) {
          expect(
            await failureOf(
              _bulk(harness).bulkMonitoring([movieRef(1), ref], 'monitored'),
            ),
            isA<Validation>(),
          );
        }
        expect(harness.sent, isEmpty);
      });
    });

    group('Radarr $version bulk rename', () {
      test('sends one RenameMovie with the movie ids', () async {
        final harness = await _answering(
          'POST command',
          version,
          'command_rename_movies',
          201,
        );

        await succeed(_bulk(harness).bulkRename(_two));

        expect(harness.sent, ['GET config/naming', 'POST command']);
        expect(sentBody(harness.server.requests.last), {
          'name': 'RenameMovie',
          'movieIds': [1, 2],
        });
      });

      test('sends nothing for no movie or a foreign title', () async {
        final harness = await _harness();

        expect(
          await failureOf(_bulk(harness).bulkRename([])),
          isA<Validation>(),
        );
        for (final ref in foreignRefs.values) {
          expect(
            await failureOf(_bulk(harness).bulkRename([movieRef(1), ref])),
            isA<Validation>(),
          );
        }
        expect(harness.sent, isEmpty);
      });
    });

    group('Radarr $version bulk delete', () {
      for (final deleteFiles in [false, true]) {
        for (final exclusion in [false, true]) {
          test('sends deleteFiles=$deleteFiles and '
              'addImportExclusion=$exclusion in one request', () async {
            final harness = await _answering(
              'DELETE movie/editor',
              version,
              'editor_delete',
              200,
            );

            await succeed(
              _bulk(harness).bulkDelete(
                _two,
                deleteFiles: deleteFiles,
                addImportExclusion: exclusion,
              ),
            );

            final request = harness.server.requests.single;
            expect(asked(request), 'DELETE movie/editor');
            expect(request.query, isEmpty);
            expect(sentBody(request), {
              'movieIds': [1, 2],
              'deleteFiles': deleteFiles,
              'addImportExclusion': exclusion,
            });
          });
        }
      }

      test('reads the recorded empty answer as accepted and forgets the '
          'movies, and only those', () async {
        expect(jsonDecode(_fixture(version, 'editor_delete')), isEmpty);
        final harness = await _answering(
          'DELETE movie/editor',
          version,
          'editor_delete',
          200,
        );

        await succeed(
          _bulk(harness)
              .bulkDelete(_two, deleteFiles: true, addImportExclusion: false),
        );

        expect(_cached(harness), [3]);
      });

      test('reports a movie that is not there and keeps the cache', () async {
        expect(
          jsonDecode(_fixture(version, 'editor_delete_unknown')),
          containsPair('message', isNotNull),
        );
        final harness = await _harness();
        harness.radarr.routes['DELETE movie/editor'] = failedAnswer(
          const ServerError(statusCode: 500),
          status: 500,
        );

        final failure = await failureOf(
          _bulk(harness)
              .bulkDelete(_two, deleteFiles: true, addImportExclusion: true),
        );

        expect(failure, isA<ServerError>());
        expect(harness.sent, ['DELETE movie/editor']);
        expect(_cached(harness), [1, 2, 3]);
      });
    });
  }

  group('a failure of', () {
    final actions =
        <String, (String, ServiceResult<void> Function(ManageHarness harness))>{
          'monitoring': (
            'PUT movie/editor',
            (harness) => _bulk(harness).bulkMonitoring(_two, 'monitored'),
          ),
          'rename': (
            'POST command',
            (harness) => _bulk(harness).bulkRename(_two),
          ),
          'delete': (
            'DELETE movie/editor',
            (harness) => _bulk(harness)
                .bulkDelete(_two, deleteFiles: true, addImportExclusion: false),
          ),
        };
    for (final MapEntry(key: name, value: (route, run)) in actions.entries) {
      for (final (failure, status) in writeFailures) {
        test('$name by ${failure.runtimeType} is shown and sent once, the '
            'cache stays', () async {
          final harness = await _harness();
          harness.radarr.routes[route] = failedAnswer(failure, status: status);

          final seen = await failureOf(run(harness));

          expect(
            seen,
            failure is NotFound && name == 'delete'
                ? isA<ServerError>()
                : same(failure),
          );
          expect(harness.sent, [
            if (name == 'rename') 'GET config/naming',
            route,
          ]);
          expect(_cached(harness), [1, 2, 3]);
        });
      }
    }

    test('delete by a missing endpoint is a server error, not a gone '
        'movie', () async {
      final harness = await _harness();
      harness.radarr.routes['DELETE movie/editor'] = failedAnswer(
        const NotFound(),
        status: 404,
      );

      final seen = await failureOf(
        _bulk(harness)
            .bulkDelete(_two, deleteFiles: false, addImportExclusion: false),
      );

      expect(seen, isA<ServerError>());
      expect((seen as ServerError).statusCode, 404);
    });
  });

  group('delete sends nothing', () {
    test('for no movie', () async {
      final harness = await _harness();

      expect(
        await failureOf(
          _bulk(harness)
              .bulkDelete([], deleteFiles: true, addImportExclusion: true),
        ),
        isA<Validation>(),
      );
      expect(harness.sent, isEmpty);
    });

    for (final MapEntry(key: name, value: ref) in foreignRefs.entries) {
      test('when one title is $name', () async {
        final harness = await _harness();

        expect(
          await failureOf(
            _bulk(harness).bulkDelete(
              [movieRef(1), ref],
              deleteFiles: true,
              addImportExclusion: true,
            ),
          ),
          isA<Validation>(),
        );
        expect(harness.sent, isEmpty);
        expect(_cached(harness), [1, 2, 3]);
      });
    }
  });
}
