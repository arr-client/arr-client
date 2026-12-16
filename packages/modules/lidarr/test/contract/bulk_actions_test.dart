import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

String _fixture(String name) =>
    File('test/fixtures/$recordedVersion/$name.json').readAsStringSync();

LibraryBulk _bulk(Harness harness) => harness.library as LibraryBulk;

Harness _answering(String name, int status) => Harness()
  ..server.writeAnswer = FakeLidarr.body(
    _fixture(name),
    status: status,
    write: true,
  );

final _two = [artistRef(1), artistRef(2)];

void main() {
  test('the Lidarr library offers the bulk actions', () {
    expect(Harness().library, isA<LibraryBulk>());
  });

  test('offers the monitor options of the artist page', () {
    expect(_bulk(Harness()).bulkMonitorOptions.map((option) => option.id), [
      'all',
      'future',
      'missing',
      'existing',
      'first',
      'latest',
      'none',
    ]);
  });

  group('bulk monitoring', () {
    for (final option in [
      'all',
      'future',
      'missing',
      'existing',
      'first',
      'latest',
      'none',
    ]) {
      test('sends $option for every artist in one request', () async {
        final harness = _answering('albumstudio_accepted', 202);

        await ok(_bulk(harness).bulkMonitoring(_two, option));

        final request = harness.server.writes.single;
        expect(harness.asked, [
          line(HttpMethod.get, 'command'),
          line(HttpMethod.post, 'albumstudio'),
        ]);
        expect(request.method, HttpMethod.post);
        expect(request.path, 'api/v1/albumstudio');
        expect(request.query, isEmpty);
        final monitored = option == 'none'
            ? <String, Object>{}
            : {'monitored': true};
        expect(sentBody(request), {
          'artist': [
            {'id': 1, ...monitored},
            {'id': 2, ...monitored},
          ],
          'monitoringOptions': {'monitor': option},
        });
      });
    }

    test('reads the recorded empty answer as accepted', () async {
      expect(jsonDecode(_fixture('albumstudio_accepted')), isEmpty);
      final harness = _answering('albumstudio_accepted', 202);

      await ok(_bulk(harness).bulkMonitoring(_two, 'none'));
    });

    for (final (name, status, fixture, expected) in [
      ('an artist that is gone', 500, 'albumstudio_unknown_id', ServerError),
      ('a refused option', 400, 'albumstudio_refused_option', Validation),
    ]) {
      test('reports $name once and sends one request', () async {
        final harness = _answering(fixture, status);

        final failure = await failureOf(
          _bulk(harness).bulkMonitoring(_two, 'all'),
        );

        expect(failure.runtimeType, expected);
        expect(harness.asked, [
          line(HttpMethod.get, 'command'),
          line(HttpMethod.post, 'albumstudio'),
        ]);
      });
    }

    for (final MapEntry(key: cause, value: (answer, expected))
        in writeFailures.entries) {
      test('reports $cause and is sent once', () async {
        final harness = Harness()..server.writeAnswer = answer;

        final failure = await failureOf(
          _bulk(harness).bulkMonitoring(_two, 'all'),
        );

        expect(failure.runtimeType, expected);
        expect(harness.server.writes, hasLength(1));
      });
    }

    test('sends nothing for no artist, an unknown option or an album', () {
      final harness = Harness();

      expect(
        () => _bulk(harness).bulkMonitoring([], 'all'),
        throwsArgumentError,
      );
      expect(
        () => _bulk(harness).bulkMonitoring(_two, 'everything'),
        throwsArgumentError,
      );
      expect(
        () => _bulk(harness).bulkMonitoring([albumRef(1)], 'all'),
        throwsArgumentError,
      );
      expect(
        () => _bulk(harness).bulkMonitoring([elsewhere], 'all'),
        throwsArgumentError,
      );
      expect(harness.server.requests, isEmpty);
    });
  });

  group('bulk rename', () {
    test('starts RenameArtist with every artist id', () async {
      final harness = _answering('rename_command_artist', 201);

      await ok(_bulk(harness).bulkRename(_two));

      expect(harness.asked, [
        line(HttpMethod.get, 'config/naming'),
        line(HttpMethod.post, 'command'),
      ]);
      final request = harness.server.writes.single;
      expect(request.method, HttpMethod.post);
      expect(request.path, 'api/v1/command');
      expect(request.query, isEmpty);
      expect(sentBody(request), {
        'name': 'RenameArtist',
        'artistIds': [1, 2],
      });
    });

    for (final MapEntry(key: cause, value: (answer, expected))
        in writeFailures.entries) {
      test('reports $cause and is sent once', () async {
        final harness = Harness()..server.writeAnswer = answer;

        final failure = await failureOf(_bulk(harness).bulkRename(_two));

        expect(failure.runtimeType, expected);
        expect(harness.server.writes, hasLength(1));
      });
    }

    test('sends nothing for no artist or another server', () {
      final harness = Harness();

      expect(() => _bulk(harness).bulkRename([]), throwsArgumentError);
      expect(() => _bulk(harness).bulkRename([elsewhere]), throwsArgumentError);
      expect(harness.server.requests, isEmpty);
    });
  });

  group('bulk delete', () {
    for (final deleteFiles in [true, false]) {
      for (final exclude in [true, false]) {
        test('states deleteFiles=$deleteFiles and '
            'addImportListExclusion=$exclude', () async {
          final harness = _answering('delete_editor_accepted', 200);

          await ok(
            _bulk(harness).bulkDelete(
              _two,
              deleteFiles: deleteFiles,
              addImportExclusion: exclude,
            ),
          );

          final request = harness.server.requests.single;
          expect(request.method, HttpMethod.delete);
          expect(request.path, 'api/v1/artist/editor');
          expect(request.query, isEmpty);
          expect(sentBody(request), {
            'artistIds': [1, 2],
            'deleteFiles': deleteFiles,
            'addImportListExclusion': exclude,
          });
        });
      }
    }

    test('forgets the deleted artists', () async {
      final harness = Harness();
      await ok(harness.library.list());
      await ok(harness.library.children(artistRef(1)));
      harness.server.requests.clear();

      await ok(
        _bulk(harness).bulkDelete(
          [artistRef(1)],
          deleteFiles: false,
          addImportExclusion: false,
        ),
      );

      expect(await harness.cache.entry(MediaKind.artist, 1), isNull);
      expect(await harness.cache.entry(MediaKind.album, 2), isNull);
    });

    test('keeps the cache when the server refuses', () async {
      final harness = _answering('delete_editor_unknown_id', 500);
      await ok(harness.library.list());
      await ok(harness.library.children(artistRef(1)));
      harness.server.requests.clear();

      final failure = await failureOf(
        _bulk(harness)
            .bulkDelete(_two, deleteFiles: false, addImportExclusion: false),
      );

      expect(failure, isA<ServerError>());
      expect(await harness.cache.entry(MediaKind.artist, 1), isNotNull);
    });

    for (final MapEntry(key: cause, value: (answer, expected))
        in writeFailures.entries) {
      test('reports $cause and is sent once', () async {
        final harness = Harness()..server.writeAnswer = answer;

        final failure = await failureOf(
          _bulk(harness)
              .bulkDelete(_two, deleteFiles: true, addImportExclusion: true),
        );

        expect(failure.runtimeType, expected);
        expect(harness.server.writes, hasLength(1));
      });
    }

    test('sends nothing for no artist or another server', () {
      final harness = Harness();

      expect(
        () =>
            _bulk(harness)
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
      expect(harness.server.requests, isEmpty);
    });
  });

  test('a bulk edit of a selection still goes to the editor', () async {
    final harness = _answering('editor_accepted', 202);

    await ok(_bulk(harness).bulkEdit(_two, const BulkEdit(monitored: true)));

    expect(harness.asked, [
      line(HttpMethod.get, 'command'),
      line(HttpMethod.put, 'artist/editor'),
    ]);
  });

  test('the recorded refusals of the editor are server errors', () async {
    for (final name in ['editor_unknown_id', 'delete_editor_unknown_id']) {
      final harness = _answering(name, 500);

      final failure = await failureOf(
        name.startsWith('delete')
            ? _bulk(
                harness,
              ).bulkDelete(_two, deleteFiles: false, addImportExclusion: false)
            : _bulk(harness).bulkEdit(_two, const BulkEdit(monitored: true)),
      );

      expect(failure, isA<ServerError>(), reason: name);
    }
  });
}
