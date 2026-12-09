import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sonarr/src/adapters/files.dart';
import 'package:sonarr/src/api/sonarr_api.dart';

import 'manage_support.dart';
import 'support.dart';

const _versions = ['4.0.0.748', '4.0.20.3014', '5.0.0.3041'];

String _fixture(String version, String name) =>
    File('test/fixtures/$version/$name.json').readAsStringSync();

ManageHarness _answering(Result<ServiceResponse, HttpError> naming) =>
    ManageHarness()
      ..sonarr.overrides['config/naming'] = naming
      ..sonarr.writeAnswer = FakeSonarr.body(
        _fixture(_versions[1], 'rename_command_files'),
        status: 201,
        write: true,
      );

final _renames = <String, Future<Object?> Function(ManageHarness harness)>{
  'RenameFiles': (harness) async =>
      SonarrFiles(SonarrApi(harness.context)).renameFiles(seriesRef(1), [1]),
  'RenameSeries': (harness) async =>
      SonarrFiles(SonarrApi(harness.context)).renameSeries([seriesRef(1)]),
  'bulk rename': (harness) async =>
      (harness.library as RenameGated).bulkRename([seriesRef(1), seriesRef(2)]),
};

Future<ServiceFailure> _refusal(Future<Object?> sent) async =>
    switch (await sent) {
      Err(error: final ServiceFailure error) => error,
      final other => fail('expected a refusal, got $other'),
    };

void main() {
  test('the Sonarr library says whether it may rename', () {
    expect(ManageHarness().library, isA<RenameGated>());
  });

  for (final version in _versions) {
    group('Sonarr $version', () {
      for (final MapEntry(key: name, value: rename) in _renames.entries) {
        test('$name sends nothing while renaming is off', () async {
          final harness = _answering(
            FakeSonarr.body(_fixture(version, 'naming_off')),
          );

          final failure = await _refusal(rename(harness));

          expect(failure, isA<RenamingRefused>());
          expect((failure as RenamingRefused).unread, isNull);
          expect(harness.sonarr.writes, isEmpty);
        });

        test('$name is sent after reading that renaming is on', () async {
          final harness = _answering(
            FakeSonarr.body(_fixture(version, 'naming_on')),
          );

          expect(await rename(harness), isA<Ok<Object?, ServiceFailure>>());

          expect(
            [
              for (final request in harness.sonarr.requests)
                '${request.method.name} ${request.path} ${request.query}',
            ],
            ['get api/v3/config/naming {}', 'post api/v3/command {}'],
          );
        });
      }

      test('answers the question without writing', () async {
        final off = _answering(
          FakeSonarr.body(_fixture(version, 'naming_off')),
        );
        final on = _answering(FakeSonarr.body(_fixture(version, 'naming_on')));

        expect(
          await failureOf((off.library as RenameGated).renamingAllowed()),
          isA<RenamingRefused>(),
        );
        await ok((on.library as RenameGated).renamingAllowed());
        expect(off.sonarr.writes, isEmpty);
        expect(on.sonarr.writes, isEmpty);
      });
    });
  }

  group('a naming setting that cannot be read', () {
    final answers = <String, (Result<ServiceResponse, HttpError>, Type)>{
      'an unreachable server': (
        const Err(HttpError(Unreachable())),
        Unreachable,
      ),
      'a rejected key': (const Err(HttpError(AuthFailed())), AuthFailed),
      'a missing endpoint': (const Err(HttpError(NotFound())), NotFound),
      'a server error': (const Err(HttpError(ServerError())), ServerError),
      'an answer without the setting': (
        FakeSonarr.body('{"id":1}'),
        MalformedResponse,
      ),
      'a setting that is text': (
        FakeSonarr.body(jsonEncode({'renameEpisodes': 'true'})),
        MalformedResponse,
      ),
      'a null setting': (
        FakeSonarr.body(jsonEncode({'renameEpisodes': null})),
        MalformedResponse,
      ),
      'a list': (FakeSonarr.body('[]'), MalformedResponse),
      'a page that is not JSON': (
        FakeSonarr.body('<html></html>'),
        MalformedResponse,
      ),
    };
    for (final MapEntry(key: cause, value: (answer, unread))
        in answers.entries) {
      for (final MapEntry(key: name, value: rename) in _renames.entries) {
        test('$name sends nothing after $cause', () async {
          final harness = _answering(answer);

          final failure = await _refusal(rename(harness));

          expect(failure, isA<RenamingRefused>());
          expect((failure as RenamingRefused).unread.runtimeType, unread);
          expect(harness.sonarr.writes, isEmpty);
        });
      }
    }
  });
}
