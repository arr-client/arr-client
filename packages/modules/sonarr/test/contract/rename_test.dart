import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sonarr/src/adapters/files.dart';
import 'package:sonarr/src/api/sonarr_api.dart';

import 'manage_support.dart';
import 'support.dart';

const _versions = ['4.0.0.748', '4.0.20.3014', '5.0.0.3041'];

Object? _fixture(String version, String name) =>
    jsonDecode(File('test/fixtures/$version/$name.json').readAsStringSync());

List<Map<String, Object?>> _records(String version, String name) =>
    (_fixture(version, name)! as List<Object?>).cast<Map<String, Object?>>();

class _Server extends FakeSonarr {
  _Server(this.version);

  final String version;

  Result<ServiceResponse, HttpError>? previewAnswer;

  Result<ServiceResponse, HttpError>? writeAnswer;

  String? previewBody;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    final path = request.path.replaceFirst('api/v3/', '');
    if (request.method == HttpMethod.get) {
      if (path == 'config/naming') {
        return FakeSonarr.body(jsonEncode(_fixture(version, 'naming_on')));
      }
      expect(path, 'rename');
      return previewAnswer ??
          FakeSonarr.body(
            previewBody ?? jsonEncode(_fixture(version, 'rename_season')),
          );
    }
    expect(path, 'command');
    final name = (sentBody(request)! as Map<String, Object?>)['name'];
    final fixture = switch (name) {
      'RenameFiles' => 'rename_command_files',
      'RenameSeries' => 'rename_command_series',
      _ => fail('not a rename: $name'),
    };
    return writeAnswer ??
        FakeSonarr.body(
          jsonEncode(_fixture(version, fixture)),
          status: 201,
          write: true,
        );
  }
}

SonarrFiles _files(_Server server) =>
    SonarrFiles(SonarrApi(Harness(server: server).context));

void main() {
  for (final version in _versions) {
    group('rename of Sonarr $version', () {
      late _Server server;
      late SonarrFiles files;
      late List<Map<String, Object?>> records;

      setUp(() {
        server = _Server(version);
        files = _files(server);
        records = _records(version, 'rename_season');
      });

      test('previews each file with its old and new path', () async {
        final items = await ok(files.renamePreview(seriesRef(1), season: 1));

        expect(items.length, records.length);
        for (final (index, item) in items.indexed) {
          final record = records[index];
          expect(item.fileId, record['episodeFileId']);
          expect(item.seasonNumber, record['seasonNumber']);
          expect(item.episodeNumbers, record['episodeNumbers']);
          expect(item.existingPath, record['existingPath']);
          expect(item.newPath, record['newPath']);
        }
        final request = server.requests.single;
        expect(request.method, HttpMethod.get);
        expect(request.path, 'api/v3/rename');
        expect(request.query, {
          'seriesId': ['1'],
          'seasonNumber': ['1'],
        });
      });

      test('previews a whole series without a season', () async {
        await ok(files.renamePreview(seriesRef(1)));

        expect(server.requests.single.query, {
          'seriesId': ['1'],
        });
      });

      test('reads an empty preview as nothing to rename', () async {
        server.previewBody = '[]';

        expect(await ok(files.renamePreview(seriesRef(1))), isEmpty);
      });

      test('refuses a preview that names no file', () async {
        server.previewBody = jsonEncode([
          {...records.first, 'episodeFileId': 0},
        ]);

        expect(
          await failureOf(files.renamePreview(seriesRef(1))),
          isA<MalformedResponse>(),
        );
      });

      for (final field in ['existingPath', 'newPath', 'seasonNumber']) {
        test('refuses a preview row without $field', () async {
          server.previewBody = jsonEncode([
            {...records.first}..remove(field),
          ]);

          expect(
            await failureOf(files.renamePreview(seriesRef(1))),
            isA<MalformedResponse>(),
          );
        });
      }

      test('refuses an answer that is not a list', () async {
        server.previewBody = '{}';

        expect(
          await failureOf(files.renamePreview(seriesRef(1))),
          isA<MalformedResponse>(),
        );
      });

      for (final MapEntry(key: cause, value: (answer, expected))
          in transportFailures.entries) {
        test('reports $cause when previewing', () async {
          server.previewAnswer = answer;

          expect(
            (await failureOf(files.renamePreview(seriesRef(1)))).runtimeType,
            expected,
          );
        });
      }

      test('reports a series the server does not have', () async {
        server.previewAnswer = FakeSonarr.body('{}', status: 404);

        expect(
          await failureOf(files.renamePreview(seriesRef(99))),
          isA<NotFound>(),
        );
      });

      test('starts RenameFiles with the series and the file ids', () async {
        final command = await ok(files.renameFiles(seriesRef(1), [1, 2]));

        expect(server.requests.map((request) => request.path), [
          'api/v3/config/naming',
          'api/v3/command',
        ]);
        final request = server.writes.single;
        expect(request.method, HttpMethod.post);
        expect(request.path, 'api/v3/command');
        expect(request.query, isEmpty);
        expect(sentBody(request), {
          'name': 'RenameFiles',
          'seriesId': 1,
          'files': [1, 2],
        });
        final accepted =
            _fixture(version, 'rename_command_files')! as Map<String, Object?>;
        expect(command.id, accepted['id']);
        expect(command.name, 'RenameFiles');
        expect(command.outcome, CommandOutcome.succeeded);
      });

      test('starts RenameSeries with the series ids', () async {
        final command = await ok(files.renameSeries([seriesRef(1)]));

        expect(sentBody(server.writes.single), {
          'name': 'RenameSeries',
          'seriesIds': [1],
        });
        expect(command.name, 'RenameSeries');
      });

      for (final MapEntry(key: cause, value: (answer, expected))
          in writeFailures.entries) {
        test('RenameFiles reports $cause and is sent once', () async {
          server.writeAnswer = answer;

          final failure = await failureOf(files.renameFiles(seriesRef(1), [1]));

          expect(failure.runtimeType, expected);
          expect(server.writes, hasLength(1));
        });
      }

      test(
        'RenameFiles reports an answer that breaks off as unknown',
        () async {
          server.writeAnswer = FakeSonarr.body('{"id":', status: 201);

          expect(
            await failureOf(files.renameFiles(seriesRef(1), [1])),
            isA<OutcomeUnknown>(),
          );
          expect(server.writes, hasLength(1));
        },
      );

      test('names no command for nothing, a wrong kind or another server', () {
        expect(() => files.renameFiles(seriesRef(1), []), throwsArgumentError);
        expect(() => files.renameFiles(seriesRef(1), [0]), throwsArgumentError);
        expect(() => files.renameFiles(elsewhere, [1]), throwsArgumentError);
        expect(
          () => files.renameFiles(episodeRef(1), [1]),
          throwsArgumentError,
        );
        expect(() => files.renameSeries([]), throwsArgumentError);
        expect(() => files.renameSeries([elsewhere]), throwsArgumentError);
        expect(() => files.renamePreview(elsewhere), throwsArgumentError);
        expect(server.requests, isEmpty);
      });
    });
  }
}
