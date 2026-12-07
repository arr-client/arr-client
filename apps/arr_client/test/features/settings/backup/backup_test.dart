library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../../app/navigation_test.dart' show open, usePhone;
import '../../../app/support.dart';

final _pin = 'ab' * 32;
final _otherPin = 'cd' * 32;
final _ca = File('../../packages/core/test/network/certs/ca.pem')
    .readAsStringSync();

const _passphrase = 'zq passphrase 888';
const _apiKey = 'zq-key-0123456789';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _until(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 6000 && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(finder, findsWidgets);
  await tester.pumpAndSettle();
}

Future<TestApp> _backup(WidgetTester tester) async {
  usePhone(tester);
  final app = await TestApp.start(tester);
  await app.pump(tester);
  await open(tester, 'More');
  await _tap(tester, find.text('Settings'));
  await tester.scrollUntilVisible(
    find.text('Export and import'),
    100,
    scrollable: find.byType(Scrollable).last,
    maxScrolls: 200,
  );
  await _tap(tester, find.text('Export and import'));
  return app;
}

String _text(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(find.byType(Text)))
    text.data ?? '',
  for (final field in tester.widgetList<RichText>(find.byType(RichText)))
    field.text.toPlainText(),
].join('\n');

Finder _button(String label) => find.widgetWithText(FilledButton, label);

Finder _confirm(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: _button(label));

Future<void> _dismissMessage(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await tester.pumpAndSettle();
}

String _uuid(int n) => '00000000-0000-4000-8000-${'$n'.padLeft(12, '0')}';

Map<String, Object?> _instance(
  String id,
  String name,
  String profileId, {
  String url = 'http://server.invalid/Films',
  String? certPin,
  String? customCa,
}) => {
  'id': id,
  'profileId': profileId,
  'name': name,
  'serviceType': 'movies',
  'url': url,
  'authKind': 'apiKey',
  'certPin': ?certPin,
  'customCa': ?customCa,
  'enabled': true,
  'sortOrder': 0,
  'links': <Object?>[],
  'createdAt': '2026-01-02T00:00:00.000Z',
};

Uint8List _file(
  List<Map<String, Object?>> instances, {
  required String profileId,
  String profile = 'Default',
  Map<String, Object?> preferences = const {},
}) => utf8.encode(
  jsonEncode({
    'format': 'arr-client-setup',
    'version': 1,
    'createdAt': '2026-11-26T12:00:00Z',
    'encrypted': false,
    'payload': {
      'profiles': [
        {'id': profileId, 'name': profile, 'sortOrder': 0},
      ],
      'instances': instances,
      'preferences': preferences,
      'subscriptions': <Object?>[],
    },
  }),
);

Future<void> _choose(WidgetTester tester, TestApp app, Uint8List file) async {
  app.documents.chosen = file;
  await _tap(tester, find.text('Import setup'));
}

Future<Instance> _saved(TestApp app, String id) async =>
    (await app.services.profiles.instance(id))!;

class _RefusingBackup implements SetupBackup {
  _RefusingBackup(this._real, this.problem);

  final SetupBackup _real;

  final BackupProblem problem;

  final gate = Completer<void>();

  @override
  Future<Result<SetupFile, BackupProblem>> read(
    List<int> bytes, {
    String? passphrase,
  }) => _real.read(bytes, passphrase: passphrase);

  @override
  Future<Result<ImportPreview, BackupProblem>> preview(SetupFile file) =>
      _real.preview(file);

  @override
  Future<Result<Uint8List, BackupProblem>> export({String? passphrase}) =>
      _real.export(passphrase: passphrase);

  @override
  Future<List<({String name, String serviceType})>> unsupportedInstances() =>
      _real.unsupportedInstances();

  @override
  Future<Result<void, BackupProblem>> apply(ImportPreview preview) async {
    await gate.future;
    return Err(problem);
  }
}

Future<void> _leave(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('More'),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDownAll(() => WidgetController.hitTestWarningShouldBeFatal = false);

  group('export', () {
    testWidgets('without sign-in details holds none and is not encrypted', (
      tester,
    ) async {
      final app = await _backup(tester);
      await app.add(movies, 'Films');
      await _tap(tester, find.text('Export setup'));
      expect(find.textContaining('is not encrypted'), findsOneWidget);

      await _tap(tester, _button('Export'));
      await _until(tester, find.text('Setup exported'));

      final MapEntry(key: name, value: bytes) =
          app.documents.saved.entries.single;
      expect(name, matches(r'^arr-client-\d{4}-\d{2}-\d{2}\.arrclient\.json$'));
      final text = utf8.decode(bytes);
      expect(text, contains('Films'));
      expect(text, isNot(contains(_apiKey)));
      expect((jsonDecode(text) as Map)['encrypted'], isFalse);
      expect(find.text('Import setup'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('with sign-in details asks for a passphrase twice', (
      tester,
    ) async {
      final app = await _backup(tester);
      await app.add(movies, 'Films');
      await _tap(tester, find.text('Export setup'));
      await _tap(tester, find.text('Include sign-in details'));
      final fields = find.byType(TextField);

      await tester.enterText(fields.first, '\u{1f511}' * 9);
      await tester.enterText(fields.last, '\u{1f511}' * 9);
      await _tap(tester, _button('Export'));
      expect(find.text('Enter at least 10 characters.'), findsOneWidget);

      await tester.enterText(fields.first, _passphrase);
      await tester.enterText(fields.last, '$_passphrase!');
      await _tap(tester, _button('Export'));
      expect(find.text('The passphrases are not the same.'), findsOneWidget);
      expect(app.documents.saved, isEmpty);

      for (final field in tester.widgetList<TextField>(fields)) {
        expect(field.obscureText, isTrue);
        expect(field.enableSuggestions, isFalse);
        expect(field.autocorrect, isFalse);
        expect(field.enableIMEPersonalizedLearning, isFalse);
      }

      await tester.enterText(fields.last, _passphrase);
      await tester.ensureVisible(_button('Export'));
      await tester.tap(_button('Export'));
      await _until(tester, find.text('Setup exported'));

      final text = utf8.decode(app.documents.saved.values.single);
      expect((jsonDecode(text) as Map)['encrypted'], isTrue);
      expect(text, isNot(contains(_apiKey)));
      expect(text, isNot(contains('Films')));
      await app.stop(tester);
    });

    for (final (width, scale) in [(400.0, 1.0), (320.0, 2.0)]) {
      testWidgets('names a saved service the build lacks, at ${width.round()} '
          'dp and ${scale}x text', (tester) async {
        final semantics = tester.ensureSemantics();
        final app = await _backup(tester);
        tester.view.physicalSize = Size(width, 800);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await app.add(movies, 'Films');
        final ghost = FakeModule('ghost', offers: {});
        await ProfileRepository(
          database: app.services.database,
          secrets: MemorySecrets(),
          log: app.services.log,
          preferences: app.services.preferences,
          modules: [ghost],
        ).addInstance(
          await app.activeProfile,
          InstanceDraft(
            name: 'Ghosts',
            serviceType: ghost.id,
            url: Uri.parse('http://server.invalid/'),
            authKind: AuthKind.apiKey,
          ),
        );
        await _tap(tester, find.text('Export setup'));

        await _tap(tester, _button('Export'));

        expect(app.documents.saved, isEmpty);
        expect(find.textContaining('Ghosts (ghost)'), findsOneWidget);
        expect(find.textContaining('Films'), findsNothing);
        expect(find.textContaining('Remove them under Services'), findsOne);
        await expectAccessibleThroughout(tester);
        semantics.dispose();
        await app.stop(tester);
      });
    }

    testWidgets('stays if no place is chosen, and says if it fails', (
      tester,
    ) async {
      final app = await _backup(tester);
      await _tap(tester, find.text('Export setup'));
      app.documents.accepts = false;

      await _tap(tester, _button('Export'));
      expect(_button('Export'), findsOneWidget);
      expect(find.text('Setup exported'), findsNothing);

      app.documents.failure = PlatformException(code: 'failed');
      await _tap(tester, _button('Export'));
      expect(
        find.text('The setup could not be exported. Try again.'),
        findsOneWidget,
      );
      await app.stop(tester);
    });
  });

  group('an export whose screen was removed says', () {
    for (final (outcome, failure, message) in [
      ('that it was saved', null, 'Setup exported'),
      (
        'that it failed',
        PlatformException(code: 'failed'),
        'The setup could not be exported. Try again.',
      ),
    ]) {
      testWidgets(outcome, (tester) async {
        final app = await _backup(tester);
        await _tap(tester, find.text('Export setup'));
        app.documents
          ..saving = Completer<void>()
          ..failure = failure;
        await tester.tap(_button('Export'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));

        await _leave(tester);
        expect(find.text('Include sign-in details'), findsNothing);
        app.documents.saving!.complete();
        await tester.pumpAndSettle();

        expect(find.widgetWithText(SnackBar, message), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(find.text('Settings'), findsOneWidget);
        await app.stop(tester);
      });
    }
  });

  group('import', () {
    testWidgets('a new certificate for a saved sign-in is made prominent, and '
        'nothing changes before confirmation', (tester) async {
      final app = await _backup(tester);
      final id = await app.add(movies, 'Films');
      final profile = await app.activeProfile;
      await _choose(
        tester,
        app,
        _file(profileId: profile, [
          _instance(id, 'Films', profile, certPin: _pin),
        ]),
      );

      expect(find.text('Check certificate trust'), findsOneWidget);
      expect(
        find.textContaining(
          'Sign-in details saved on this device are kept, and will be sent',
        ),
        findsOneWidget,
      );
      expect(find.text('New accepted certificate, SHA-256'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Check certificate trust')).dy,
        lessThan(tester.getTopLeft(find.text('Settings').last).dy),
      );
      expect((await _saved(app, id)).certPin, isNull);

      await _tap(tester, _button('Import'));
      final dialog = find.byType(AlertDialog);
      expect(
        find.descendant(
          of: dialog,
          matching: find.textContaining(
            'Saved sign-in details of these will be sent to servers that '
            'those certificates vouch for: Films.',
          ),
        ),
        findsOneWidget,
      );
      await _tap(tester, find.text('Cancel'));
      expect((await _saved(app, id)).certPin, isNull);

      await _tap(tester, _button('Import'));
      await _tap(tester, _confirm('Trust and import'));
      await _until(tester, find.text('Setup imported'));

      expect((await _saved(app, id)).certPin, _pin);
      expect((await app.services.profiles.credential(id))!.apiKey, _apiKey);
      await app.stop(tester);
    });

    testWidgets('an authority and a changed pin are shown with what is trusted '
        'now', (tester) async {
      final app = await _backup(tester);
      final id = await app.add(movies, 'Films');
      final profile = await app.activeProfile;
      await _choose(
        tester,
        app,
        _file(profileId: profile, [
          _instance(id, 'Films', profile, certPin: _pin),
        ]),
      );
      await _tap(tester, _button('Import'));
      await _tap(tester, _confirm('Trust and import'));
      await _until(tester, find.text('Setup imported'));

      await _dismissMessage(tester);
      await _choose(
        tester,
        app,
        _file(profileId: profile, [
          _instance(id, 'Films', profile, certPin: _otherPin, customCa: _ca),
        ]),
      );

      expect(find.text('Accepted now, SHA-256'), findsOneWidget);
      expect(find.text('New certificate authority, SHA-256'), findsOneWidget);
      expect(
        find.textContaining('Every certificate that this certificate'),
        findsOneWidget,
      );
      await app.stop(tester);
    });

    testWidgets('trust that stays is listed without a warning', (tester) async {
      final app = await _backup(tester);
      final id = await app.add(movies, 'Films');
      final profile = await app.activeProfile;
      final file = _file(profileId: profile, [
        _instance(id, 'Films', profile, certPin: _pin, customCa: _ca),
      ]);
      await _choose(tester, app, file);
      await _tap(tester, _button('Import'));
      await _tap(tester, _confirm('Trust and import'));
      await _until(tester, find.text('Setup imported'));

      await _dismissMessage(tester);
      await _choose(tester, app, file);

      expect(find.text('Check certificate trust'), findsNothing);
      expect(
        find.text('Accepted certificate, unchanged, SHA-256'),
        findsOneWidget,
      );
      expect(
        find.text('Certificate authority, unchanged, SHA-256'),
        findsOneWidget,
      );
      expect(find.text('Saved sign-in details are kept'), findsOneWidget);
      await _tap(tester, _button('Import'));
      expect(_confirm('Import'), findsOneWidget);
      expect(_button('Trust and import'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('address changes say what happens to the sign-in details', (
      tester,
    ) async {
      final app = await _backup(tester);
      final moved = await app.add(movies, 'Films');
      final elsewhere = await app.add(movies, 'More films');
      final profile = await app.activeProfile;
      await _choose(
        tester,
        app,
        _file(profileId: profile, [
          _instance(
            moved,
            'Films',
            profile,
            url: 'http://server.invalid/other',
          ),
          _instance(
            elsewhere,
            'More films',
            profile,
            url: 'http://elsewhere.invalid/films',
          ),
        ]),
      );

      expect(find.text('Address: http://server.invalid/other'), findsOneWidget);
      expect(
        find.text('Address now: http://server.invalid/Films'),
        findsOneWidget,
      );
      expect(
        find.textContaining('kept and will be sent to the new address'),
        findsOneWidget,
      );
      expect(
        find.textContaining('removed, because the address is of another'),
        findsOneWidget,
      );
      await app.stop(tester);
    });

    testWidgets('a renamed replacement is named as it is saved', (
      tester,
    ) async {
      final app = await _backup(tester);
      final films = await app.add(movies, 'Films');
      final shows = await app.add(movies, 'Shows');
      final profile = await app.activeProfile;
      await _choose(
        tester,
        app,
        _file(profileId: profile, [
          _instance(films, 'Shows', profile, certPin: _pin),
          _instance(
            shows,
            'Films',
            profile,
            url: 'http://server.invalid/Shows',
          ),
        ]),
      );

      expect(
        find.descendant(
          of: find.byKey(ValueKey('instance-$films')),
          matching: find.text('Replaces the saved service Films'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(ValueKey('instance-$shows')),
          matching: find.text('Replaces the saved service Shows'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(ValueKey('trust-$films')),
          matching: find.textContaining('Replaces the saved service Films'),
        ),
        findsOneWidget,
      );
      await _tap(tester, _button('Import'));
      expect(
        find.textContaining(
          'those certificates vouch for: Shows (saved as Films).',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('trust is added for: Shows (saved as Films).'),
        findsOneWidget,
      );
      await app.stop(tester);
    });

    testWidgets(
      'services that keep their sign-in details are warned of first',
      (tester) async {
        final app = await _backup(tester);
        final kept = await app.add(movies, 'Kept');
        final profile = await app.activeProfile;
        await _choose(
          tester,
          app,
          _file(profileId: profile, [
            _instance(
              _uuid(2),
              'New',
              profile,
              url: 'http://new.invalid',
              certPin: _pin,
            ),
            _instance(
              kept,
              'Kept',
              profile,
              url: 'http://server.invalid/Kept',
              certPin: _pin,
            ),
          ]),
        );

        expect(
          tester.getTopLeft(find.byKey(ValueKey('trust-$kept'))).dy,
          lessThan(
            tester.getTopLeft(find.byKey(ValueKey('trust-${_uuid(2)}'))).dy,
          ),
        );
        await _tap(tester, _button('Import'));
        expect(
          find.textContaining('Certificate trust is added for: Kept, New.'),
          findsOneWidget,
        );
        await app.stop(tester);
      },
    );

    testWidgets('a service with nothing saved is not said to keep or send it', (
      tester,
    ) async {
      final app = await _backup(tester);
      final id = await app.add(movies, 'Films');
      await app.secrets.delete('cred/$id');
      final profile = await app.activeProfile;
      await _choose(
        tester,
        app,
        _file(profileId: profile, [
          _instance(id, 'Films', profile, certPin: _pin),
        ]),
      );

      expect(
        find.text('No sign-in details saved here or in the file'),
        findsOneWidget,
      );
      expect(
        find.textContaining('No sign-in details are saved for this service'),
        findsOneWidget,
      );
      expect(find.textContaining('are kept, and will be sent'), findsNothing);
      await _tap(tester, _button('Import'));
      expect(find.textContaining('Certificate trust is added'), findsOneWidget);
      expect(find.textContaining('Saved sign-in details of'), findsNothing);
      await app.stop(tester);
    });

    group('a failure during the import', () {
      Future<(TestApp, String)> moving(WidgetTester tester) async {
        final app = await _backup(tester);
        final id = await app.add(movies, 'Films');
        final profile = await app.activeProfile;
        await _choose(
          tester,
          app,
          _file(profileId: profile, [
            _instance(id, 'Films', profile, url: 'http://elsewhere.invalid'),
          ]),
        );
        return (app, id);
      }

      Future<void> confirm(WidgetTester tester) async {
        await _tap(tester, _button('Import'));
        await tester.tap(_confirm('Import'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }

      Future<void> unchanged(TestApp app, String id) async {
        expect((await _saved(app, id)).url.host, 'server.invalid');
        expect((await app.services.profiles.credential(id))!.apiKey, _apiKey);
      }

      const failed = 'The setup could not be imported. Try again.';

      testWidgets('is said above the preview, and nothing changes', (
        tester,
      ) async {
        final (app, id) = await moving(tester);
        app.secrets.deleteFailure = const FileSystemException('zq');

        await _tap(tester, _button('Import'));
        await _tap(tester, _confirm('Import'));

        expect(find.text(failed), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
        expect(_button('Import'), findsOneWidget);
        await unchanged(app, id);
        await app.stop(tester);
      });

      for (final destination in ['More', 'Home']) {
        testWidgets('is said after $destination was chosen meanwhile', (
          tester,
        ) async {
          final (app, id) = await moving(tester);
          app.secrets
            ..deleting = Completer<void>()
            ..deleteFailure = const FileSystemException('zq');
          await confirm(tester);

          await tester.tap(
            find.descendant(
              of: find.byType(NavigationBar),
              matching: find.text(destination),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          expect(find.text('Import setup'), findsNothing);
          app.secrets.deleting!.complete();
          await tester.pumpAndSettle();

          expect(find.widgetWithText(SnackBar, failed), findsOneWidget);
          expect(tester.takeException(), isNull);
          await unchanged(app, id);
          await app.stop(tester);
        });
      }

      testWidgets('success is said after the screen was left too', (
        tester,
      ) async {
        final (app, id) = await moving(tester);
        app.secrets.deleting = Completer<void>();
        await confirm(tester);

        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('More'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Import setup'), findsNothing);
        app.secrets.deleting!.complete();
        await tester.pumpAndSettle();

        expect(find.text('Setup imported'), findsOneWidget);
        expect((await _saved(app, id)).url.host, 'elsewhere.invalid');
        await app.stop(tester);
      });
    });

    group('a refusal after the screen was removed says', () {
      for (final (outcome, problem, message) in [
        (
          'that the setup changed',
          BackupProblem.outdatedPreview,
          'Your setup changed after the preview. Nothing was imported. Choose '
              'the file again.',
        ),
        (
          'why',
          BackupProblem.unreadableRecord,
          'Something saved on this device cannot be read, so the file cannot '
              'be compared with it. Nothing was imported.',
        ),
      ]) {
        testWidgets(outcome, (tester) async {
          final app = await _backup(tester);
          final refusing = _RefusingBackup(app.services.backup, problem);
          app.services.backup = refusing;
          await _choose(
            tester,
            app,
            _file(profileId: _uuid(1), [
              _instance(_uuid(2), 'Films', _uuid(1)),
            ]),
          );
          await _tap(tester, _button('Import'));
          await tester.tap(_confirm('Import'));
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));

          await _leave(tester);
          expect(find.text('Nothing changes until you confirm.'), findsNothing);
          refusing.gate.complete();
          await tester.pumpAndSettle();

          expect(find.widgetWithText(SnackBar, message), findsOneWidget);
          expect(tester.takeException(), isNull);
          await app.stop(tester);
        });
      }
    });

    testWidgets('lists settings, new records, suffixed names and what is '
        'kept', (tester) async {
      final app = await _backup(tester);
      await app.add(movies, 'Films');
      final profile = await app.activeProfile;
      await _choose(
        tester,
        app,
        _file(
          profileId: _uuid(1),
          profile: 'Default',
          preferences: {'themeMode': 'dark', 'loadThirdPartyArtwork': false},
          [_instance(_uuid(2), 'Films', _uuid(1))],
        ),
      );

      final text = _text(tester);
      expect(text, contains('The file was not encrypted'));
      expect(text, contains('Follow system now, Dark after the import'));
      expect(text, contains('Artwork from public sites'));
      expect(text, contains('On now, Off after the import'));
      expect(text, contains('Profile: Default (2)'));
      expect(text, contains('New profile'));
      expect(text, contains('Named Default in the file'));
      expect(text, contains('No sign-in details in the file'));
      expect(text, contains('that the file does not name are kept'));
      expect((await app.services.profiles.profiles()), hasLength(1));
      expect(profile, isNot(_uuid(1)));
      await app.stop(tester);
    });

    testWidgets('a fresh install says that the empty profile is removed', (
      tester,
    ) async {
      final app = await _backup(tester);
      await _choose(
        tester,
        app,
        _file(profileId: _uuid(1), [_instance(_uuid(2), 'Films', _uuid(1))]),
      );

      expect(
        find.text('The empty profile Default is removed.'),
        findsOneWidget,
      );
      await _tap(tester, _button('Import'));
      await _tap(tester, _confirm('Import'));
      await _until(tester, find.text('Setup imported'));
      expect(await app.activeProfile, _uuid(1));
      await app.stop(tester);
    });

    testWidgets('a change after the preview shows it again', (tester) async {
      final app = await _backup(tester);
      final id = await app.add(movies, 'Films');
      final profile = await app.activeProfile;
      await _choose(
        tester,
        app,
        _file(profileId: profile, [_instance(id, 'Cinema', profile)]),
      );
      await app.services.profiles.updateInstance(
        id,
        InstanceDraft(
          name: 'Renamed',
          serviceType: movies.id,
          url: Uri.parse('http://server.invalid/Films'),
          authKind: AuthKind.apiKey,
        ),
      );

      await _tap(tester, _button('Import'));
      await _tap(tester, _confirm('Import'));

      expect(
        find.textContaining('Your setup changed after the preview'),
        findsOneWidget,
      );
      expect((await _saved(app, id)).name, 'Renamed');
      expect(_button('Import'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('an encrypted file asks for its passphrase', (tester) async {
      final app = await _backup(tester);
      final id = await app.add(movies, 'Films');
      app.documents.chosen = (await tester.runAsync(() async {
        final made = await app.services.backup.export(passphrase: _passphrase);
        return (made as Ok<Uint8List, BackupProblem>).value;
      }))!;
      await tester.tap(find.text('Import setup'));
      await _until(tester, _button('Decrypt'));

      await tester.enterText(find.byType(TextField), 'not the passphrase');
      await tester.tap(_button('Decrypt'));
      await tester.pump();
      await _until(
        tester,
        find.textContaining('The passphrase is wrong or the file is damaged'),
      );

      await tester.enterText(find.byType(TextField), _passphrase);
      await tester.tap(_button('Decrypt'));
      await tester.pump();
      await _until(tester, find.text('Nothing changes until you confirm.'));
      expect(find.text('Uses the sign-in details in the file'), findsOneWidget);
      expect(_text(tester), isNot(contains(_apiKey)));
      expect((await _saved(app, id)).name, 'Films');
      await app.stop(tester);
    });

    testWidgets('a file that is refused says why', (tester) async {
      final app = await _backup(tester);

      await _choose(tester, app, utf8.encode('nonsense'));
      expect(find.textContaining('not a setup export'), findsOneWidget);
      expect(_button('Import'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await _choose(tester, app, Uint8List(1024 * 1024 + 1));
      expect(find.textContaining('larger than 1 MiB'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('no file chosen does nothing, and one that cannot be read is '
        'said', (tester) async {
      final app = await _backup(tester);

      await _tap(tester, find.text('Import setup'));
      expect(find.text('Export setup'), findsOneWidget);

      app.documents.failure = PlatformException(code: 'failed');
      await _tap(tester, find.text('Import setup'));
      expect(
        find.text('The file could not be read. Choose it again.'),
        findsOneWidget,
      );
      await app.stop(tester);
    });

    testWidgets('names from a file cannot disguise themselves', (tester) async {
      final app = await _backup(tester);
      await _choose(
        tester,
        app,
        _file(profileId: _uuid(1), [
          _instance(_uuid(2), 'a\u{202e}b\nc', _uuid(1), certPin: _pin),
        ]),
      );

      final text = _text(tester);
      expect(text, contains('a\u{fffd}b c'));
      expect(text, isNot(contains('\u{202e}')));
      await app.stop(tester);
    });

    testWidgets('the preview fits large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = await _backup(tester);
      await _choose(
        tester,
        app,
        _file(
          profileId: _uuid(1),
          preferences: {'themeMode': 'dark'},
          [
            _instance(
              _uuid(2),
              'Films',
              _uuid(1),
              certPin: _pin,
              customCa: _ca,
            ),
          ],
        ),
      );

      expect(find.text('Check certificate trust'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await app.stop(tester);
    });
  });
}
