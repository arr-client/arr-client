import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/src/adapters/files.dart';
import 'package:radarr/src/api/radarr_api.dart';

import 'library_support.dart';
import 'manage_support.dart';

const _versions = ['5.6.0.8846', '7.0.3.10918'];

Object? _fixture(String version, String name) => jsonDecode(
  File('test/fixtures/versions/$version/$name.json').readAsStringSync(),
);

RadarrFiles _files(ManageHarness harness) =>
    RadarrFiles(RadarrApi(harness.context), instanceId);

ManageHarness _serving(String version, {String preview = 'rename_movie'}) {
  final harness = ManageHarness();
  harness.radarr.routes['GET config/naming'] = replyJson(
    _fixture(version, 'naming_on'),
  );
  harness.radarr.routes['GET rename'] = replyJson(_fixture(version, preview));
  harness.radarr.routes['POST command'] = replyJson(
    _fixture(version, 'rename_command_files'),
    status: 201,
  );
  return harness;
}

void main() {
  for (final version in _versions) {
    group('rename of Radarr $version', () {
      test('previews the file with its old and new name', () async {
        final harness = _serving(version);
        final wire = (_fixture(version, 'rename_movie')! as List<Object?>)
            .cast<Map<String, Object?>>();

        final items = await succeed(_files(harness).renamePreview(movieRef(1)));

        expect(items, hasLength(wire.length));
        expect(items.single.fileId, wire.single['movieFileId']);
        expect(items.single.existingPath, wire.single['existingPath']);
        expect(items.single.newPath, wire.single['newPath']);
        final request = harness.server.requests.single;
        expect(request.method, HttpMethod.get);
        expect(request.path, 'api/v3/rename');
        expect(request.query, {
          'movieId': ['1'],
        });
      });

      test('reads an empty preview as nothing to rename', () async {
        final harness = _serving(version, preview: 'rename_nothing');

        expect(
          await succeed(_files(harness).renamePreview(movieRef(1))),
          isEmpty,
        );
      });

      test('starts RenameFiles with the movie and the file ids', () async {
        final harness = _serving(version);

        final command = await succeed(
          _files(harness).renameFiles(movieRef(1), [1]),
        );

        expect(harness.sent, ['GET config/naming', 'POST command']);
        final request = harness.server.requests.last;
        expect(request.method, HttpMethod.post);
        expect(request.path, 'api/v3/command');
        expect(request.query, isEmpty);
        expect(sentBody(request), {
          'name': 'RenameFiles',
          'movieId': 1,
          'files': [1],
        });
        final accepted =
            _fixture(version, 'rename_command_files')! as Map<String, Object?>;
        expect(command.id, accepted['id']);
        expect(command.name, 'RenameFiles');
        expect(command.outcome, CommandOutcome.pending);
      });

      test('sends the movie and every file id as a number', () async {
        final harness = _serving(version);

        await succeed(_files(harness).renameFiles(movieRef(1), [4, 2]));

        final body =
            sentBody(harness.server.requests.last)! as Map<String, Object?>;
        expect(body['movieId'], isA<int>());
        expect(
          (body['files']! as List<Object?>).every((id) => id is int),
          isTrue,
        );
      });

      test('sends the ids as given, in one command', () async {
        final harness = _serving(version);

        await succeed(_files(harness).renameFiles(movieRef(1), [4, 2]));

        expect(harness.sent, ['GET config/naming', 'POST command']);
        expect(sentBody(harness.server.requests.last), {
          'name': 'RenameFiles',
          'movieId': 1,
          'files': [4, 2],
        });
      });
    });
  }

  group('rename', () {
    for (final field in ['existingPath', 'newPath', 'movieFileId']) {
      test('refuses a preview row without $field', () async {
        final row = (_fixture(_versions.last, 'rename_movie')! as List<Object?>)
            .cast<Map<String, Object?>>()
            .single;
        final harness = ManageHarness();
        harness.radarr.routes['GET rename'] = replyJson([
          {...row}..remove(field),
        ]);

        expect(
          await failureOf(_files(harness).renamePreview(movieRef(1))),
          isA<MalformedResponse>(),
        );
      });
    }

    test('refuses a preview that names no file', () async {
      final row = (_fixture(_versions.last, 'rename_movie')! as List<Object?>)
          .cast<Map<String, Object?>>()
          .single;
      final harness = ManageHarness();
      harness.radarr.routes['GET rename'] = replyJson([
        {...row, 'movieFileId': 0},
      ]);

      expect(
        await failureOf(_files(harness).renamePreview(movieRef(1))),
        isA<MalformedResponse>(),
      );
    });

    test('refuses an answer that is not a list', () async {
      final harness = ManageHarness();
      harness.radarr.routes['GET rename'] = replyJson({});

      expect(
        await failureOf(_files(harness).renamePreview(movieRef(1))),
        isA<MalformedResponse>(),
      );
    });

    for (final (failure, status) in writeFailures) {
      test('reports ${failure.runtimeType} when previewing', () async {
        final harness = ManageHarness();
        harness.radarr.routes['GET rename'] = failedAnswer(
          failure,
          status: status,
        );

        expect(
          await failureOf(_files(harness).renamePreview(movieRef(1))),
          same(failure),
        );
      });

      test(
        'RenameFiles reports ${failure.runtimeType} and is sent once',
        () async {
          final harness = ManageHarness();
          harness.radarr.routes['POST command'] = failedAnswer(
            failure,
            status: status,
          );

          expect(
            await failureOf(_files(harness).renameFiles(movieRef(1), [1])),
            same(failure),
          );
          expect(harness.sent, ['GET config/naming', 'POST command']);
        },
      );
    }

    test('RenameFiles reports an answer that breaks off as unknown', () async {
      final harness = ManageHarness();
      harness.radarr.routes['POST command'] = reply('{"id":', status: 201);

      expect(
        await failureOf(_files(harness).renameFiles(movieRef(1), [1])),
        isA<OutcomeUnknown>(),
      );
      expect(harness.sent, ['GET config/naming', 'POST command']);
    });

    test('names no command for nothing, a wrong kind or another server', () {
      final harness = ManageHarness();
      final files = _files(harness);
      const elsewhere = ItemRef(
        instanceId: 'i2',
        kind: MediaKind.movie,
        remoteId: 1,
      );

      expect(() => files.renameFiles(movieRef(1), []), throwsArgumentError);
      expect(() => files.renameFiles(movieRef(1), [0]), throwsArgumentError);
      expect(
        () => files.renameFiles(movieRef(1), [1, -2]),
        throwsArgumentError,
      );
      expect(() => files.renameFiles(elsewhere, [1]), throwsArgumentError);
      expect(
        () => files.renameFiles(foreignRefs['a series']!, [1]),
        throwsArgumentError,
      );
      expect(() => files.renamePreview(elsewhere), throwsArgumentError);
      expect(
        () => files.renamePreview(foreignRefs['a series']!),
        throwsArgumentError,
      );
      expect(harness.server.requests, isEmpty);
    });
  });
}
