import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _versions = [recordedVersion, bookshelfVersion];

final _both = [authorRef(1), authorRef(2)];

Harness _naming(String state, [String version = recordedVersion]) => Harness()
  ..server.naming = record(
    state == 'on' ? 'config_naming_renaming' : 'config_naming',
    version,
  );

RenameGated _library(Harness harness) => harness.library as RenameGated;

Future<RenamingRefused> _refusal(ServiceResult<void> result) async =>
    await failureOf(result) as RenamingRefused;

void main() {
  final asked = line(HttpMethod.get, 'config/naming');

  for (final version in _versions) {
    group('with the naming of $version', () {
      test('files are renamed once renaming is read as on', () async {
        final harness = _naming('on', version);

        await ok(_library(harness).bulkRename(_both));

        expect(harness.asked, [asked, line(HttpMethod.post, 'command')]);
        expect(sentBody(harness.server.writes.single), {
          'name': 'RenameAuthor',
          'authorIds': [1, 2],
        });
      });

      test('nothing is sent while renaming is off', () async {
        final harness = _naming('off', version);

        final refusal = await _refusal(_library(harness).bulkRename(_both));

        expect(refusal.unread, isNull);
        expect(harness.asked, [asked]);
      });

      test('the check only reads', () async {
        final on = _naming('on', version);
        final off = _naming('off', version);

        await ok(_library(on).renamingAllowed());
        await _refusal(_library(off).renamingAllowed());

        expect(on.asked, [asked]);
        expect(off.asked, [asked]);
      });
    });
  }

  final unreadable = {
    for (final MapEntry(:key, :value) in writeFailures.entries) key: value.$1,
    'a missing endpoint': FakeReadarr.body('', status: 404),
    'a login page': FakeReadarr.body('<html/>', contentType: 'text/html'),
    'an answer that is no object': FakeReadarr.body('[]'),
    'an answer without the setting': FakeReadarr.body('{"id":1}'),
    'a setting that is no boolean': FakeReadarr.body('{"renameBooks":"true"}'),
    'a null setting': FakeReadarr.body('{"renameBooks":null}'),
  };

  for (final MapEntry(key: name, value: answer) in unreadable.entries) {
    test('sends nothing after $name', () async {
      final harness = Harness()..server.overrides['config/naming'] = answer;

      final refusal = await _refusal(_library(harness).bulkRename(_both));

      expect(refusal.unread, isNotNull);
      expect(harness.asked, [asked]);
    });
  }
}
