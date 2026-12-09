import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readarr/src/l10n/generated/readarr_localizations.dart';
import 'package:ui/ui.dart';

import 'support.dart';

const _versions = [recordedVersion, bookshelfVersion];

final _both = [authorRef(1), authorRef(2)];

Harness _naming(String state, [String version = recordedVersion]) =>
    Harness()..server.naming = record('manage_naming_renaming_$state', version);

LibraryRenameCheck _library(Harness harness) =>
    harness.library as LibraryRenameCheck;

Future<String> _said(WidgetTester tester, ServiceFailure failure) async {
  late String said;
  await tester.pumpWidget(
    Localizations(
      locale: const Locale('en'),
      delegates: const [
        ReadarrLocalizations.delegate,
        UiLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
      ],
      child: Builder(
        builder: (context) {
          said = (failure as NotReady).reason(context);
          return const SizedBox();
        },
      ),
    ),
  );
  await tester.pump();
  return said;
}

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

        expect(
          await failureOf(_library(harness).bulkRename(_both)),
          isA<NotReady>(),
        );

        expect(harness.asked, [asked]);
      });

      test('the check only reads', () async {
        final on = _naming('on', version);
        final off = _naming('off', version);

        await ok(_library(on).checkRename());
        expect(await failureOf(_library(off).checkRename()), isA<NotReady>());

        expect(on.asked, [asked]);
        expect(off.asked, [asked]);
      });
    });
  }

  testWidgets('says that renaming is off and what it would do', (tester) async {
    final failure = await failureOf(_library(_naming('off')).checkRename());

    final said = await _said(tester, failure);

    expect(said, startsWith('Renaming is turned off on this server.'));
    expect(said, contains('move files out of their book folders'));
    expect(said, contains('nothing was sent'));
  });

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
    testWidgets('sends nothing and says so after $name', (tester) async {
      final harness = Harness()..server.overrides['config/naming'] = answer;

      final failure = await failureOf(_library(harness).bulkRename(_both));

      expect(harness.asked, [asked]);
      final said = await _said(tester, failure);
      expect(said, startsWith('The naming setting of this server could not'));
      expect(said, contains('Nothing was sent.'));
      expect(said.split('\n').length, greaterThan(1));
    });
  }
}
