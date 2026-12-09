import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/adapters/files.dart';

import 'support.dart';

const _versions = ['2.0.7.3849', '3.1.6.5079'];

String _fixture(String version, String name) =>
    File('test/fixtures/$version/$name.json').readAsStringSync();

Harness _answering(Result<ServiceResponse, HttpError> naming) => Harness()
  ..server.overrides['config/naming'] = naming
  ..server.writeAnswer = FakeLidarr.body(
    _fixture(_versions.last, 'rename_command_files'),
    status: 201,
    write: true,
  );

RenameGated _library(Harness harness) => harness.library as RenameGated;

final _renames = <String, Future<Object?> Function(Harness harness)>{
  'RenameFiles': (harness) async =>
      harness.files.run(FileJob.rename, artistRef(1), [1]),
  'RenameArtist': (harness) async =>
      _library(harness).bulkRename([artistRef(1), artistRef(2)]),
};

Future<ServiceFailure> _refusal(Future<Object?> sent) async =>
    switch (await sent) {
      Err(error: final ServiceFailure error) => error,
      final other => fail('expected a refusal, got $other'),
    };

void main() {
  test('the Lidarr library says whether it may rename', () {
    expect(Harness().library, isA<RenameGated>());
  });

  for (final version in _versions) {
    group('Lidarr $version', () {
      Result<ServiceResponse, HttpError> naming(String name) =>
          FakeLidarr.body(_fixture(version, name));

      for (final MapEntry(key: name, value: rename) in _renames.entries) {
        test('$name sends nothing while renaming is off', () async {
          final harness = _answering(naming('naming_off'));

          final failure = await _refusal(rename(harness));

          expect(failure, isA<RenamingRefused>());
          expect((failure as RenamingRefused).unread, isNull);
          expect(harness.server.writes, isEmpty);
        });

        test('$name is sent after reading that renaming is on', () async {
          final harness = _answering(naming('naming_on'));

          expect(await rename(harness), isA<Ok<Object?, ServiceFailure>>());

          expect(harness.asked, [
            line(HttpMethod.get, 'config/naming'),
            line(HttpMethod.post, 'command'),
          ]);
          expect(harness.server.requests.first.query, isEmpty);
        });
      }

      test('answers the question for renaming only', () async {
        final off = _answering(naming('naming_off'));

        expect(
          await failureOf(off.files.allowed(FileJob.rename)),
          isA<RenamingRefused>(),
        );
        expect(
          await failureOf(_library(off).renamingAllowed()),
          isA<RenamingRefused>(),
        );
        off.server.requests.clear();
        await ok(off.files.allowed(FileJob.retag));
        expect(off.server.requests, isEmpty);
      });

      test('retags while renaming is off', () async {
        final harness = _answering(naming('naming_off'));

        await ok(harness.files.run(FileJob.retag, artistRef(1), [1]));

        expect(harness.asked, [line(HttpMethod.post, 'command')]);
      });
    });
  }

  for (final version in _versions) {
    group('Lidarr $version removing tags before a retag', () {
      for (final (name, expected) in [
        ('metadataprovider_scrub_on', TagScrub.on),
        ('metadataprovider_scrub_off', TagScrub.off),
      ]) {
        test('is read from $name with one GET', () async {
          final harness = Harness()
            ..server.overrides['config/metadataprovider'] = FakeLidarr.body(
              _fixture(version, name),
            );

          expect(await harness.files.tagScrub(), expected);

          expect(harness.asked, [
            line(HttpMethod.get, 'config/metadataprovider'),
          ]);
          expect(harness.server.requests.single.query, isEmpty);
        });
      }
    });
  }

  group('a tag setting that cannot be read is unknown', () {
    for (final (cause, answer)
        in <(String, Result<ServiceResponse, HttpError>)>[
          ('after an unreachable server', const Err(HttpError(Unreachable()))),
          ('after a rejected key', const Err(HttpError(AuthFailed()))),
          ('without the setting', FakeLidarr.body('{"id":1}')),
          ('when it is text', FakeLidarr.body('{"scrubAudioTags":"false"}')),
          ('when the answer is a list', FakeLidarr.body('[]')),
        ]) {
      test(cause, () async {
        final harness = Harness()
          ..server.overrides['config/metadataprovider'] = answer;

        expect(await harness.files.tagScrub(), TagScrub.unknown);
      });
    }
  });

  group('a naming setting that cannot be read', () {
    final answers = <String, (Result<ServiceResponse, HttpError>, Type)>{
      'an unreachable server': (
        const Err(HttpError(Unreachable())),
        Unreachable,
      ),
      'a rejected key': (const Err(HttpError(AuthFailed())), AuthFailed),
      'a missing endpoint': (const Err(HttpError(NotFound())), NotFound),
      'an answer without the setting': (
        FakeLidarr.body('{"id":1}'),
        MalformedResponse,
      ),
      'a setting that is text': (
        FakeLidarr.body(jsonEncode({'renameTracks': 'true'})),
        MalformedResponse,
      ),
      'a list': (FakeLidarr.body('[]'), MalformedResponse),
    };
    for (final MapEntry(key: cause, value: (answer, unread))
        in answers.entries) {
      for (final MapEntry(key: name, value: rename) in _renames.entries) {
        test('$name sends nothing after $cause', () async {
          final harness = _answering(answer);

          final failure = await _refusal(rename(harness));

          expect(failure, isA<RenamingRefused>());
          expect((failure as RenamingRefused).unread.runtimeType, unread);
          expect(harness.server.writes, isEmpty);
        });
      }
    }
  });
}
