import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sonarr/src/adapters/files.dart';
import 'package:sonarr/src/api/sonarr_api.dart';
import 'package:sonarr/src/models/series_file.dart';

import 'manage_support.dart';
import 'support.dart';

typedef _Version = ({
  String name,
  String files,
  String definitions,
  String languages,
  int series,
});

const _versions = <_Version>[
  (
    name: '4.0.0.748',
    files: 'episodefile_5',
    definitions: 'qualitydefinition',
    languages: 'language',
    series: 5,
  ),
  (
    name: '4.0.20.3014',
    files: 'episodefile_1',
    definitions: 'activity_qualitydefinition',
    languages: 'activity_language',
    series: 1,
  ),
  (
    name: '5.0.0.3041',
    files: 'episodefile_5',
    definitions: 'qualitydefinition',
    languages: 'language',
    series: 5,
  ),
];

List<Map<String, Object?>> _fixture(String version, String name) =>
    (jsonDecode(File('test/fixtures/$version/$name.json').readAsStringSync())!
            as List<Object?>)
        .cast<Map<String, Object?>>();

class _Server extends FakeSonarr {
  _Server(this.version);

  final _Version version;

  Result<ServiceResponse, HttpError>? writeAnswer;

  String? filesBody;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    final path = request.path.replaceFirst('api/v3/', '');
    if (request.method != HttpMethod.get) {
      expect(path, 'episodefile/bulk');
      return writeAnswer ?? FakeSonarr.body('{}', status: 202, write: true);
    }
    switch (path) {
      case 'episodefile':
        expect(request.query, {
          'seriesId': ['${version.series}'],
        });
        return FakeSonarr.body(
          filesBody ?? jsonEncode(_fixture(version.name, version.files)),
        );
      case 'qualitydefinition':
        return FakeSonarr.body(
          jsonEncode(_fixture(version.name, version.definitions)),
        );
      case 'language':
        return FakeSonarr.body(
          jsonEncode(_fixture(version.name, version.languages)),
        );
    }
    fail('unexpected read: $path');
  }
}

Harness _harness(_Server server) => Harness(server: server);

SonarrFiles _files(Harness harness) => SonarrFiles(SonarrApi(harness.context));

Map<String, Object?> _quality(Map<String, Object?> record) =>
    record['quality']! as Map<String, Object?>;

void main() {
  for (final version in _versions) {
    group('episode files of Sonarr ${version.name}', () {
      late _Server server;
      late SonarrFiles files;
      late List<Map<String, Object?>> records;

      setUp(() {
        server = _Server(version);
        files = _files(_harness(server));
        records = _fixture(version.name, version.files);
      });

      test('are read with every field the list shows', () async {
        final read = await ok(
          files.read(
            ItemRef(
              instanceId: instanceId,
              kind: MediaKind.series,
              remoteId: version.series,
            ),
          ),
        );

        expect(read.length, records.length);
        for (final (index, file) in read.indexed) {
          final record = records[index];
          final quality = _quality(record['quality']! as Map<String, Object?>);
          expect(file.id, record['id']);
          expect(file.seasonNumber, record['seasonNumber']);
          expect(file.relativePath, record['relativePath']);
          expect(file.path, record['path']);
          expect(file.size, record['size']);
          expect(file.quality?.id, quality['id']);
          expect(file.quality?.name, quality['name']);
          expect(
            file.revision,
            (record['quality']! as Map<String, Object?>)['revision'],
          );
          expect(
            [for (final language in file.languages) language.id],
            [
              for (final language in record['languages']! as List<Object?>)
                (language! as Map<String, Object?>)['id'],
            ],
          );
          expect(file.releaseGroup, record['releaseGroup']);
          expect(file.cutoffNotMet, record['qualityCutoffNotMet']);
          expect(file.customFormatScore, record['customFormatScore']);
          expect(file.customFormats, isEmpty);
          expect(file.addedAt, DateTime.parse(record['dateAdded']! as String));
          if (record['mediaInfo'] case final Map<String, Object?> media) {
            expect(file.video, contains(media['videoCodec']! as String));
            expect(file.video, contains(media['resolution']! as String));
            expect(file.audio, contains(media['audioCodec']! as String));
            expect(file.runTime, media['runTime']);
          } else {
            expect(file.video, isNull);
            expect(file.audio, isNull);
          }
        }
        expect(server.requests.single.method, HttpMethod.get);
        expect(server.requests.single.path, 'api/v3/episodefile');
      });

      test(
        'read a custom format by its name and a cutoff that is unknown',
        () async {
          server.filesBody = jsonEncode([
            {
              ...records.first,
              'customFormats': [
                {
                  'id': 3,
                  'name': 'Remux Tier',
                  'includeCustomFormatWhenRenaming': false,
                },
                {'id': 4},
              ],
              'customFormatScore': 175,
              'sceneName': 'Show.S01E01.720p',
            },
            {...records.first, 'id': 999}..remove('qualityCutoffNotMet'),
          ]);

          final read = await ok(
            files.read(
              ItemRef(
                instanceId: instanceId,
                kind: MediaKind.series,
                remoteId: version.series,
              ),
            ),
          );

          expect(read.first.customFormats, ['Remux Tier']);
          expect(read.first.customFormatScore, 175);
          expect(read.first.sceneName, 'Show.S01E01.720p');
          expect(read.last.cutoffNotMet, isNull);
        },
      );

      test(
        'offer the qualities and the languages the server defines',
        () async {
          final choices = await ok(files.choices());

          final definitions = _fixture(version.name, version.definitions);
          expect(
            [for (final choice in choices.qualities) choice.quality.id],
            [for (final record in definitions) _quality(record)['id']],
          );
          for (final (index, choice) in choices.qualities.indexed) {
            expect(choice.definition, _quality(definitions[index]));
            expect(choice.quality.name, _quality(definitions[index])['name']);
          }
          final languages = _fixture(version.name, version.languages);
          expect(choices.languages, isNotEmpty);
          expect(
            choices.languages.every((language) => language.id >= 0),
            isTrue,
          );
          expect(
            [for (final language in choices.languages) language.id],
            [
              for (final record in languages)
                if ((record['id']! as int) >= 0) record['id'],
            ],
          );
          expect(
            [for (final request in server.requests) request.path],
            ['api/v3/qualitydefinition', 'api/v3/language'],
          );
        },
      );

      test(
        'are changed with one PUT of a list, one object for each file',
        () async {
          final read = await ok(
            files.read(
              ItemRef(
                instanceId: instanceId,
                kind: MediaKind.series,
                remoteId: version.series,
              ),
            ),
          );
          final choices = await ok(files.choices());
          final bluray = choices.qualities.firstWhere(
            (choice) => choice.quality.name == 'Bluray-1080p',
          );
          final german = choices.languages.firstWhere(
            (language) => language.name == 'German',
          );
          server.requests.clear();

          await ok(
            files.edit(
              read,
              FileChange(
                quality: bluray,
                languages: [german],
                releaseGroup: 'NEWGROUP',
              ),
            ),
          );

          final request = server.requests.single;
          expect(request.method, HttpMethod.put);
          expect(request.path, 'api/v3/episodefile/bulk');
          expect(request.query, isEmpty);
          expect(sentBody(request), [
            for (final file in read)
              {
                'id': file.id,
                'quality': {
                  'quality': bluray.definition,
                  'revision': ?file.revision,
                },
                'languages': [
                  {'id': german.id, 'name': 'German'},
                ],
                'releaseGroup': 'NEWGROUP',
              },
          ]);
        },
      );

      test('send only the field that changes', () async {
        final read = await ok(
          files.read(
            ItemRef(
              instanceId: instanceId,
              kind: MediaKind.series,
              remoteId: version.series,
            ),
          ),
        );
        server.requests.clear();

        await ok(files.edit(read, const FileChange(releaseGroup: 'ONLY')));
        await ok(
          files.edit(
            read,
            const FileChange(languages: [Language(id: 1, name: 'English')]),
          ),
        );

        final bodies = [
          for (final request in server.requests)
            sentBody(request)! as List<Object?>,
        ];
        expect(bodies.first, [
          for (final file in read) {'id': file.id, 'releaseGroup': 'ONLY'},
        ]);
        expect(bodies.last, [
          for (final file in read)
            {
              'id': file.id,
              'languages': [
                {'id': 1, 'name': 'English'},
              ],
            },
        ]);
      });

      test('are deleted with one DELETE that names them', () async {
        final read = await ok(
          files.read(
            ItemRef(
              instanceId: instanceId,
              kind: MediaKind.series,
              remoteId: version.series,
            ),
          ),
        );
        server.requests.clear();

        await ok(files.delete(read));

        final request = server.requests.single;
        expect(request.method, HttpMethod.delete);
        expect(request.path, 'api/v3/episodefile/bulk');
        expect(request.query, isEmpty);
        expect(sentBody(request), {
          'episodeFileIds': [for (final file in read) file.id],
        });
      });
    });
  }

  group('a bulk write', () {
    final version = _versions[1];
    late _Server server;
    late SonarrFiles files;
    late List<SeriesFile> read;

    setUp(() async {
      server = _Server(version);
      files = _files(_harness(server));
      read = await ok(
        files.read(
          ItemRef(
            instanceId: instanceId,
            kind: MediaKind.series,
            remoteId: version.series,
          ),
        ),
      );
      server.requests.clear();
    });

    for (final MapEntry(key: cause, value: (answer, expected))
        in writeFailures.entries) {
      test('of an edit reports $cause and is sent once', () async {
        server.writeAnswer = answer;

        final failure = await failureOf(
          files.edit(read, const FileChange(releaseGroup: 'X')),
        );

        expect(failure.runtimeType, expected);
        expect(server.requests.length, 1);
      });

      test('of a deletion reports $cause and is sent once', () async {
        server.writeAnswer = answer;

        final failure = await failureOf(files.delete(read));

        expect(failure.runtimeType, expected);
        expect(server.requests.length, 1);
      });
    }

    test('refuses an empty list and an empty change', () async {
      await expectProgrammingError(
        () => files.edit(const [], const FileChange(releaseGroup: 'X')),
      );
      await expectProgrammingError(() => files.edit(read, const FileChange()));
      await expectProgrammingError(() => files.delete(const []));
      expect(server.requests, isEmpty);
    });
  });

  group('a list of files', () {
    final version = _versions[1];
    final series = seriesRef(version.series);

    test('that is not a list is malformed', () async {
      final server = _Server(version)..filesBody = '{"message":"x"}';
      expect(
        await failureOf(_files(_harness(server)).read(series)),
        isA<MalformedResponse>(),
      );
    });

    test('with a file that has no id is malformed', () async {
      final server = _Server(version)
        ..filesBody = jsonEncode([
          {...(_fixture(version.name, version.files).first)..remove('id')},
        ]);
      expect(
        await failureOf(_files(_harness(server)).read(series)),
        isA<MalformedResponse>(),
      );
    });

    test('of another instance is refused', () async {
      final server = _Server(version);
      await expectProgrammingError(
        () => _files(_harness(server)).read(elsewhere),
      );
      expect(server.requests, isEmpty);
    });
  });
}
