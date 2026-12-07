import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/src/adapters/files.dart';
import 'package:radarr/src/api/radarr_api.dart';
import 'package:radarr/src/models/file_change.dart';
import 'package:radarr/src/models/media_file_record.dart';

import 'library_support.dart';
import 'manage_support.dart';

const _versions = ['5.6.0.8846', '7.0.3.10918'];

Object? _fixture(String version, String name) => jsonDecode(
  File('test/fixtures/versions/$version/$name.json').readAsStringSync(),
);

List<Map<String, Object?>> _records(String version, String name) =>
    records(_fixture(version, name));

RadarrFiles _files(ManageHarness harness) =>
    RadarrFiles(RadarrApi(harness.context), instanceId);

ManageHarness _serving(String version, {int status = 202}) {
  final harness = ManageHarness();
  harness.radarr.routes['GET qualitydefinition'] = replyJson(
    _fixture(version, 'qualitydefinition'),
  );
  harness.radarr.routes['GET language'] = replyJson(
    _fixture(version, 'language'),
  );
  harness.radarr.routes['PUT moviefile/editor'] = replyJson(
    _fixture(version, 'moviefile_editor'),
    status: status,
  );
  return harness;
}

MediaFile _file(String version) =>
    readMediaFile(_records(version, 'moviefile_1').first);

void main() {
  for (final version in _versions) {
    group('the movie file card of Radarr $version', () {
      test('reads every detail the card shows', () {
        for (final record in _records(version, 'moviefile_1')) {
          final file = readMediaFile(record);

          expect(file.id, record['id']);
          expect(file.path, record['path']);
          expect(file.relativePath, record['relativePath']);
          expect(file.size, record['size']);
          expect(file.releaseGroup, record['releaseGroup']);
          expect(file.sceneName, record['sceneName']);
          expect(file.customFormatScore, record['customFormatScore']);
          expect(file.qualityCutoffNotMet, record['qualityCutoffNotMet']);
          expect(file.addedAt, DateTime.parse(record['dateAdded']! as String));
          final quality = record['quality']! as Map<String, Object?>;
          expect(file.quality?.id, (quality['quality']! as Map)['id']);
          expect(file.qualityRevision, quality['revision']);
          expect(
            [for (final language in file.languages) language.id],
            [
              for (final language in record['languages']! as List<Object?>)
                (language! as Map<String, Object?>)['id'],
            ],
          );
          expect(
            file.customFormats,
            hasLength((record['customFormats']! as List<Object?>).length),
          );
          final info = record['mediaInfo']! as Map<String, Object?>;
          expect(file.video, contains(info['videoCodec']! as String));
          expect(file.video, contains(info['resolution']! as String));
          expect(file.videoBitDepth, info['videoBitDepth']);
          expect(file.audio, contains(info['audioCodec']! as String));
          expect(file.mediaRunTime, info['runTime']);
        }
      });

      test(
        'reads a custom format by its name and tolerates what is missing',
        () {
          final record = {
            ..._records(version, 'moviefile_1').first,
            'customFormats': [
              {'id': 3, 'name': 'Remux Tier'},
              {'id': 4},
            ],
            'customFormatScore': 175,
            'sceneName': 'Movie.2020.1080p-GRP',
          }..remove('mediaInfo');

          final file = readMediaFile(record);

          expect(file.customFormats, ['Remux Tier']);
          expect(file.customFormatScore, 175);
          expect(file.sceneName, 'Movie.2020.1080p-GRP');
          expect(file.video, isNull);
          expect(file.audio, isNull);
          expect(file.subtitles, isNull);
          expect(
            readMediaFile({...record}..remove('qualityCutoffNotMet'))
                .qualityCutoffNotMet,
            isFalse,
          );
        },
      );

      test('offers the qualities and languages the server defines', () async {
        final harness = _serving(version);

        final choices = await succeed(_files(harness).choices());

        final definitions = _records(version, 'qualitydefinition');
        expect(
          [for (final choice in choices.qualities) choice.quality.id],
          [
            for (final record in definitions)
              (record['quality']! as Map<String, Object?>)['id'],
          ],
        );
        for (final (index, choice) in choices.qualities.indexed) {
          expect(choice.definition, definitions[index]['quality']);
        }
        expect(choices.languages, isNotEmpty);
        expect(choices.languages.every((language) => language.id >= 0), isTrue);
        expect(harness.sent, ['GET qualitydefinition', 'GET language']);
      });

      test('changes quality, languages and release group with one PUT of '
          'moviefile/editor, keeping the revision', () async {
        final harness = _serving(version);
        final files = _files(harness);
        final choices = await succeed(files.choices());
        final file = readMediaFile({
          ..._records(version, 'moviefile_1').first,
          'quality': {
            'quality': {'id': 7, 'name': 'Bluray-1080p'},
            'revision': {'version': 2, 'real': 1, 'isRepack': true},
          },
        });
        final bluray = choices.qualities.firstWhere(
          (choice) => choice.quality.name == 'Bluray-2160p',
        );
        final german = choices.languages.firstWhere(
          (language) => language.name == 'German',
        );
        harness.server.requests.clear();

        await succeed(
          files.edit(
            file,
            FileChange(
              quality: bluray,
              languages: [german],
              releaseGroup: 'NEWGRP',
            ),
          ),
        );

        final request = harness.server.requests.single;
        expect(request.method, HttpMethod.put);
        expect(request.path, 'api/v3/moviefile/editor');
        expect(request.query, isEmpty);
        expect(sentBody(request), {
          'movieFileIds': [file.id],
          'quality': {
            'quality': bluray.definition,
            'revision': {'version': 2, 'real': 1, 'isRepack': true},
          },
          'languages': [
            {'id': german.id, 'name': german.name},
          ],
          'releaseGroup': 'NEWGRP',
        });
      });

      test('sends only what is changed, and never a path', () async {
        final harness = _serving(version);
        final files = _files(harness);
        final file = _file(version);

        await succeed(
          files.edit(file, const FileChange(releaseGroup: 'ONLYGRP')),
        );

        final body =
            sentBody(harness.server.requests.single)! as Map<String, Object?>;
        expect(body, {
          'movieFileIds': [file.id],
          'releaseGroup': 'ONLYGRP',
        });
        for (final forbidden in ['path', 'relativePath', 'sceneName']) {
          expect(body.containsKey(forbidden), isFalse);
        }
      });

      test('the recorded answer of the server carries the new values', () {
        final answered = _records(version, 'moviefile_editor').single;

        final file = readMediaFile(answered);

        expect(file.releaseGroup, isNotNull);
        expect(file.quality?.name, 'Bluray-2160p');
        expect(file.languages.single.name, 'German');
      });

      for (final (failure, status) in writeFailures) {
        test('a ${failure.runtimeType} on the change is returned and the '
            'change is sent once', () async {
          final harness = _serving(version);
          harness.radarr.routes['PUT moviefile/editor'] = failedAnswer(
            failure,
            status: status,
          );

          final result = await failureOf(
            _files(harness)
                .edit(_file(version), const FileChange(releaseGroup: 'GRP')),
          );

          expect(result, same(failure));
          expect(harness.sent, ['PUT moviefile/editor']);
        });
      }

      test('names no change for nothing', () {
        final harness = _serving(version);

        expect(
          () => _files(harness).edit(_file(version), const FileChange()),
          throwsArgumentError,
        );
        expect(harness.sent, isEmpty);
      });

      test(
        'a failed list of qualities stops the form before any write',
        () async {
          final harness = _serving(version);
          harness.radarr.routes['GET qualitydefinition'] = failedAnswer(
            const ServerError(statusCode: 500),
            status: 500,
          );

          expect(
            await failureOf(_files(harness).choices()),
            isA<ServerError>(),
          );
          expect(harness.sent, ['GET qualitydefinition']);
        },
      );
    });
  }
}
