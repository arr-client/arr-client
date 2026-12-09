import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'manage_support.dart';
import 'support.dart';

const _versions = ['4.0.0.748', '4.0.20.3014', '5.0.0.3041'];

String _fixture(String version, String name) =>
    File('test/fixtures/$version/$name.json').readAsStringSync();

LibraryBulk _bulk(ManageHarness harness) => harness.library as LibraryBulk;

ManageHarness _answering(String version, String name, int status) =>
    ManageHarness()
      ..sonarr.writeAnswer = FakeSonarr.body(
        _fixture(version, name),
        status: status,
        write: true,
      );

final _two = [seriesRef(1), seriesRef(2)];

Future<ManageHarness> _loaded() async {
  final harness = ManageHarness();
  await ok(harness.library.list());
  harness.sonarr.requests.clear();
  return harness;
}

void main() {
  test('the Sonarr library offers the bulk actions', () {
    expect(ManageHarness().library, isA<LibraryBulk>());
  });

  for (final version in _versions) {
    group('Sonarr $version bulk season pass', () {
      for (final option in [
        'all',
        'future',
        'missing',
        'existing',
        'recent',
        'pilot',
        'firstSeason',
        'lastSeason',
        'monitorSpecials',
        'unmonitorSpecials',
        'none',
      ]) {
        test('sends $option for every series in one request', () async {
          final harness = _answering(version, 'seasonpass_accepted', 202);

          await ok(_bulk(harness).bulkMonitoring(_two, option));

          final request = harness.sonarr.requests.single;
          expect(request.method, HttpMethod.post);
          expect(request.path, 'api/v3/seasonpass');
          expect(request.query, isEmpty);
          expect(sentBody(request), {
            'series': [
              {'id': 1},
              {'id': 2},
            ],
            'monitoringOptions': {'monitor': option},
          });
        });
      }

      test('reads the recorded empty answer as accepted', () async {
        expect(jsonDecode(_fixture(version, 'seasonpass_accepted')), isEmpty);
        final harness = _answering(version, 'seasonpass_accepted', 202);

        await ok(_bulk(harness).bulkMonitoring(_two, 'none'));
      });

      for (final (name, status, fixture, expected) in [
        ('a series that is gone', 500, 'seasonpass_unknown_id', ServerError),
        ('a refused option', 400, 'seasonpass_refused_option', Validation),
      ]) {
        test('reports $name once and sends one request', () async {
          final harness = _answering(version, fixture, status);

          final failure = await failureOf(
            _bulk(harness).bulkMonitoring(_two, 'all'),
          );

          expect(failure.runtimeType, expected);
          expect(harness.asked, [line(HttpMethod.post, 'seasonpass')]);
        });
      }

      for (final MapEntry(key: cause, value: (answer, expected))
          in writeFailures.entries) {
        test('reports $cause and is sent once', () async {
          final harness = ManageHarness()..sonarr.writeAnswer = answer;

          final failure = await failureOf(
            _bulk(harness).bulkMonitoring(_two, 'all'),
          );

          expect(failure.runtimeType, expected);
          expect(harness.sonarr.writes, hasLength(1));
        });
      }

      test('sends nothing for no series, an unknown option or a movie', () {
        final harness = ManageHarness();

        expect(
          () => _bulk(harness).bulkMonitoring([], 'all'),
          throwsArgumentError,
        );
        expect(
          () => _bulk(harness).bulkMonitoring(_two, 'everything'),
          throwsArgumentError,
        );
        expect(
          () => _bulk(harness).bulkMonitoring([movie.item], 'all'),
          throwsArgumentError,
        );
        expect(
          () => _bulk(harness).bulkMonitoring([elsewhere], 'all'),
          throwsArgumentError,
        );
        expect(harness.sonarr.requests, isEmpty);
      });
    });

    group('Sonarr $version bulk rename', () {
      test('starts RenameSeries with every series id', () async {
        final harness = _answering(version, 'rename_command_series', 201);

        await ok(_bulk(harness).bulkRename(_two));

        expect(harness.sonarr.requests.map((request) => request.path), [
          'api/v3/config/naming',
          'api/v3/command',
        ]);
        final request = harness.sonarr.writes.single;
        expect(request.method, HttpMethod.post);
        expect(request.path, 'api/v3/command');
        expect(request.query, isEmpty);
        expect(sentBody(request), {
          'name': 'RenameSeries',
          'seriesIds': [1, 2],
        });
      });

      for (final MapEntry(key: cause, value: (answer, expected))
          in writeFailures.entries) {
        test('reports $cause and is sent once', () async {
          final harness = ManageHarness()..sonarr.writeAnswer = answer;

          final failure = await failureOf(_bulk(harness).bulkRename(_two));

          expect(failure.runtimeType, expected);
          expect(harness.sonarr.writes, hasLength(1));
        });
      }

      test('sends nothing for no series or another server', () {
        final harness = ManageHarness();

        expect(() => _bulk(harness).bulkRename([]), throwsArgumentError);
        expect(
          () => _bulk(harness).bulkRename([elsewhere]),
          throwsArgumentError,
        );
        expect(harness.sonarr.requests, isEmpty);
      });
    });

    group('Sonarr $version bulk delete', () {
      for (final deleteFiles in [true, false]) {
        for (final exclude in [true, false]) {
          test('states deleteFiles=$deleteFiles and '
              'addImportListExclusion=$exclude', () async {
            final harness = _answering(version, 'delete_editor_accepted', 200);

            await ok(
              _bulk(harness).bulkDelete(
                _two,
                deleteFiles: deleteFiles,
                addImportExclusion: exclude,
              ),
            );

            final request = harness.sonarr.requests.single;
            expect(request.method, HttpMethod.delete);
            expect(request.path, 'api/v3/series/editor');
            expect(request.query, isEmpty);
            expect(sentBody(request), {
              'seriesIds': [1, 2],
              'deleteFiles': deleteFiles,
              'addImportListExclusion': exclude,
            });
          });
        }
      }

      test('forgets the deleted series in the cache', () async {
        final harness = await _loaded();
        expect(await harness.cachedSeries(), contains(1));
        harness.sonarr.writeAnswer = FakeSonarr.body(
          _fixture(version, 'delete_editor_accepted'),
          write: true,
        );

        await ok(
          _bulk(harness).bulkDelete(
            [seriesRef(1)],
            deleteFiles: false,
            addImportExclusion: false,
          ),
        );

        expect(await harness.cachedSeries(), isNot(contains(1)));
      });

      for (final (name, fixture) in [
        ('a series that is gone', 'delete_editor_unknown_id'),
        (
          'one series that is gone among others',
          'delete_editor_partly_unknown',
        ),
      ]) {
        test(
          'reports $name once, sends one request, keeps the cache',
          () async {
            final harness = await _loaded();
            harness.sonarr.writeAnswer = FakeSonarr.body(
              _fixture(version, fixture),
              status: 500,
              write: true,
            );

            final failure = await failureOf(
              _bulk(
                harness,
              ).bulkDelete(_two, deleteFiles: true, addImportExclusion: true),
            );

            expect(failure, isA<ServerError>());
            expect(harness.asked, [line(HttpMethod.delete, 'series/editor')]);
            expect(await harness.cachedSeries(), contains(1));
          },
        );
      }

      for (final MapEntry(key: cause, value: (answer, expected))
          in writeFailures.entries) {
        test('reports $cause and is sent once', () async {
          final harness = ManageHarness()..sonarr.writeAnswer = answer;

          final failure = await failureOf(
            _bulk(
              harness,
            ).bulkDelete(_two, deleteFiles: false, addImportExclusion: false),
          );

          expect(failure.runtimeType, expected);
          expect(harness.sonarr.writes, hasLength(1));
        });
      }

      test('sends nothing for no series or another server', () {
        final harness = ManageHarness();

        expect(
          () => _bulk(harness)
              .bulkDelete([], deleteFiles: false, addImportExclusion: false),
          throwsArgumentError,
        );
        expect(
          () => _bulk(harness).bulkDelete(
            [elsewhere],
            deleteFiles: false,
            addImportExclusion: false,
          ),
          throwsArgumentError,
        );
        expect(harness.sonarr.requests, isEmpty);
      });
    });
  }
}
