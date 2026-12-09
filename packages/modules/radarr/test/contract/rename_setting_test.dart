import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/src/adapters/files.dart';
import 'package:radarr/src/api/radarr_api.dart';

import 'library_support.dart';
import 'manage_support.dart';

const _versions = ['5.6.0.8846', '7.0.3.10918'];

ManageHarness _answering(Result<ServiceResponse, HttpError> naming) {
  final harness = ManageHarness();
  harness.radarr.routes['GET config/naming'] = naming;
  harness.radarr.routes['POST command'] = replyJson(
    namingFixture('7.0.3.10918', 'rename_command_files'),
    status: 201,
  );
  return harness;
}

RenameGated _library(ManageHarness harness) => harness.library as RenameGated;

final _renames = <String, Future<Object?> Function(ManageHarness harness)>{
  'RenameFiles': (harness) async => RadarrFiles(
    RadarrApi(harness.context),
    instanceId,
  ).renameFiles(movieRef(1), [1]),
  'bulk rename': (harness) async =>
      _library(harness).bulkRename([movieRef(1), movieRef(2)]),
};

Future<ServiceFailure> _refusal(Future<Object?> sent) async =>
    switch (await sent) {
      Err(error: final ServiceFailure error) => error,
      final other => fail('expected a refusal, got $other'),
    };

void main() {
  test('the Radarr library says whether it may rename', () {
    expect(ManageHarness().library, isA<RenameGated>());
  });

  for (final version in _versions) {
    group('Radarr $version', () {
      Result<ServiceResponse, HttpError> naming(String name) =>
          replyJson(namingFixture(version, name));

      for (final MapEntry(key: name, value: rename) in _renames.entries) {
        test('$name sends nothing while renaming is off', () async {
          final harness = _answering(naming('naming_off'));

          final failure = await _refusal(rename(harness));

          expect(failure, isA<RenamingRefused>());
          expect((failure as RenamingRefused).unread, isNull);
          expect(harness.sent, ['GET config/naming']);
        });

        test('$name is sent after reading that renaming is on', () async {
          final harness = _answering(naming('naming_on'));

          expect(await rename(harness), isA<Ok<Object?, ServiceFailure>>());

          expect(harness.sent, ['GET config/naming', 'POST command']);
          expect(harness.server.requests.first.query, isEmpty);
        });
      }

      test('answers the question without writing', () async {
        final off = _answering(naming('naming_off'));
        final on = _answering(naming('naming_on'));

        expect(
          await failureOf(_library(off).renamingAllowed()),
          isA<RenamingRefused>(),
        );
        await succeed(_library(on).renamingAllowed());
        expect(off.sent, ['GET config/naming']);
        expect(on.sent, ['GET config/naming']);
      });
    });
  }

  group('a naming setting that cannot be read', () {
    final answers = <String, (Result<ServiceResponse, HttpError>, Type)>{
      'an unreachable server': (
        failedAnswer(const Unreachable(), status: 0),
        Unreachable,
      ),
      'a rejected key': (
        failedAnswer(const AuthFailed(), status: 401),
        AuthFailed,
      ),
      'a missing endpoint': (
        failedAnswer(const NotFound(), status: 404),
        NotFound,
      ),
      'an answer without the setting': (
        replyJson({'id': 1}),
        MalformedResponse,
      ),
      'a setting that is text': (
        replyJson({'renameMovies': 'true'}),
        MalformedResponse,
      ),
      'a list': (replyJson(<Object>[]), MalformedResponse),
    };
    for (final MapEntry(key: cause, value: (answer, unread))
        in answers.entries) {
      for (final MapEntry(key: name, value: rename) in _renames.entries) {
        test('$name sends nothing after $cause', () async {
          final harness = _answering(answer);

          final failure = await _refusal(rename(harness));

          expect(failure, isA<RenamingRefused>());
          expect((failure as RenamingRefused).unread.runtimeType, unread);
          expect(harness.sent, ['GET config/naming']);
        });
      }
    }
  });
}
