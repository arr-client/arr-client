library;

import 'dart:async';

import 'package:arr_client/app/navigation/locations.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';

import '../../app/support.dart';
import 'instance_form_test.dart'
    show FormModule, SignIn, button, enter, go, openForm, press, saved, start;

const _secret =
    'A39B3892D1E4EF4DAF3E8446B12563B9203375DA0622AD1AC9B82EBB94282D31';
const _code = QuickConnectCode(code: '490769', secret: _secret);
const _session = 'connect.sid=zq-session-1234567890';

class QuickSignIn extends SignIn implements QuickConnectHandler {
  Result<QuickConnectCode, QuickConnectFailure> started = const Ok(_code);
  final answers = <Result<bool, QuickConnectFailure>>[];
  Result<String, QuickConnectFailure> completed = const Ok(_session);
  Completer<void>? startGate;

  var starts = 0;
  var checks = 0;
  var completes = 0;

  @override
  Future<Result<QuickConnectCode, QuickConnectFailure>> start(
    ServiceHttpClient http,
  ) async {
    starts++;
    await startGate?.future;
    return started;
  }

  @override
  Future<Result<bool, QuickConnectFailure>> isApproved(
    ServiceHttpClient http,
    QuickConnectCode code,
  ) async {
    checks++;
    return answers.isEmpty ? const Ok(false) : answers.removeAt(0);
  }

  @override
  Future<Result<String, QuickConnectFailure>> complete(
    ServiceHttpClient http,
    QuickConnectCode code,
  ) async {
    completes++;
    return completed;
  }
}

class QuickModule extends FormModule {
  QuickModule()
    : super(authKinds: const [AuthKind.apiKey, AuthKind.quickConnect]);

  final quick = QuickSignIn();

  @override
  SessionHandler? get sessionHandler => quick;
}

Future<(TestApp, QuickModule)> _open(WidgetTester tester) async {
  final module = QuickModule();
  final (app, _) = await start(tester, module: module);
  await openForm(tester);
  await press(tester, find.text('Jellyfin Quick Connect'));
  await enter(tester, 'address', '192.168.1.10:5055');
  return (app, module);
}

Future<void> _getCode(WidgetTester tester) async {
  final get = find.byKey(const ValueKey('quickConnect'));
  await tester.ensureVisible(get);
  await tester.pumpAndSettle();
  await tester.tap(get);
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('offers Quick Connect and asks for a code before a test', (
    tester,
  ) async {
    final (app, module) = await _open(tester);

    expect(find.text('Not signed in yet'), findsOneWidget);
    expect(
      find.textContaining('no password is typed or stored'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('password')), findsNothing);
    expect(find.byKey(const ValueKey('username')), findsNothing);
    await press(tester, button('Test connection'));

    expect(
      find.text('Get a code and approve it before testing or saving.'),
      findsOneWidget,
    );
    expect(module.probed, isEmpty);
    expect(module.quick.starts, 0);
    expect(button('Save without testing'), findsNothing);
    expect(button('Add service'), findsNothing);
    expect(await saved(app), isEmpty);
    await app.stop(tester);
  });

  testWidgets(
    'shows the code, signs in on approval and stores only a session',
    (tester) async {
      final (app, module) = await _open(tester);
      module.quick.answers.addAll(const [Ok(false), Ok(true)]);

      await _getCode(tester);

      expect(find.text('490769'), findsOneWidget);
      expect(
        find.textContaining('Open Jellyfin on another device'),
        findsOneWidget,
      );
      expect(module.quick.checks, 0);
      await tester.pump(const Duration(seconds: 3));
      expect(module.quick.checks, 1);
      expect(find.text('490769'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(module.quick.completes, 1);
      expect(find.text('490769'), findsNothing);
      expect(find.text('Signed in with Quick Connect'), findsOneWidget);
      await press(tester, button('Test connection'));
      await press(tester, button('Add service'));

      final instance = (await saved(app)).single;
      expect(instance.authKind, AuthKind.quickConnect);
      final credential = await app.services.profiles.credential(instance.id);
      expect(credential?.sessionCookie, _session);
      expect(credential?.username, isNull);
      expect(credential?.password, isNull);
      expect(credential?.apiKey, isNull);
      expect(module.quick.credentials, isEmpty);
      await app.stop(tester);
    },
  );

  testWidgets('keeps the secret out of the log', (tester) async {
    final (app, module) = await _open(tester);
    module.quick.answers.add(const Ok(true));

    await _getCode(tester);
    app.services.log.log(LogLevel.info, 'asking with $_secret');
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    app.services.log.log(LogLevel.info, 'signed in with $_session');
    app.services.log.log(LogLevel.info, 'bare zq-session-1234567890 value');

    final exported = app.services.log.export();
    expect(exported, isNot(contains(_secret)));
    expect(exported, isNot(contains('zq-session-1234567890')));
    expect(exported, contains('[redacted]'));
    await app.stop(tester);
  });

  testWidgets('cancel stops the asking and signs nothing in', (tester) async {
    final (app, module) = await _open(tester);
    await _getCode(tester);
    await tester.pump(const Duration(seconds: 3));
    final asked = module.quick.checks;

    await tester.tap(button('Cancel'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 30));

    expect(module.quick.checks, asked);
    expect(find.text('490769'), findsNothing);
    expect(find.text('Not signed in yet'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('the back button cancels as well', (tester) async {
    final (app, module) = await _open(tester);
    await _getCode(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final asked = module.quick.checks;
    await tester.pump(const Duration(seconds: 30));

    expect(find.text('490769'), findsNothing);
    expect(module.quick.checks, asked);
    await app.stop(tester);
  });

  testWidgets('closing the form while waiting ends the asking', (tester) async {
    final (app, module) = await _open(tester);
    await _getCode(tester);
    await tester.pump(const Duration(seconds: 3));

    go(tester, '/');
    await tester.pumpAndSettle();
    final asked = module.quick.checks;
    await tester.pump(const Duration(seconds: 30));

    expect(module.quick.checks, asked);
    await app.stop(tester);
  });

  testWidgets('asks nothing while the app is in the background', (
    tester,
  ) async {
    final (app, module) = await _open(tester);
    await _getCode(tester);
    await tester.pump(const Duration(seconds: 3));
    final asked = module.quick.checks;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 60));
    expect(module.quick.checks, asked);

    module.quick.answers.add(const Ok(true));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(module.quick.checks, asked + 1);
    expect(find.text('Signed in with Quick Connect'), findsOneWidget);
    await app.stop(tester);
  });

  group('says what went wrong', () {
    const cases = <(QuickConnectFailure, String, bool)>[
      (
        QuickConnectUnsupported(),
        'This server has no Quick Connect. It needs Seerr 3',
        false,
      ),
      (QuickConnectRefused(), 'Seerr refused Quick Connect', true),
      (
        QuickConnectNotJellyfin(),
        'This Seerr is not set up with Jellyfin',
        false,
      ),
      (QuickConnectUnavailable(), 'Seerr could not start Quick Connect.', true),
      (
        QuickConnectMalformed(),
        'The server answered in a way the app does not understand',
        true,
      ),
      (
        QuickConnectNetwork(Unreachable()),
        'The server could not be asked:',
        true,
      ),
    ];
    for (final (failure, text, retry) in cases) {
      testWidgets('when it cannot start: ${failure.runtimeType}', (
        tester,
      ) async {
        final (app, module) = await _open(tester);
        module.quick.started = Err(failure);

        await _getCode(tester);

        expect(find.textContaining(text), findsOneWidget);
        expect(find.text('Quick Connect did not sign in'), findsOneWidget);
        expect(find.byIcon(Icons.error_outline), findsWidgets);
        expect(button('Get a new code'), retry ? findsOneWidget : findsNothing);
        expect(button('Close'), findsOneWidget);
        await press(tester, button('Close'));
        expect(find.text('Not signed in yet'), findsOneWidget);
        await app.stop(tester);
      });
    }

    const later = <(QuickConnectFailure, String, bool)>[
      (QuickConnectExpired(), 'The code ran out before it was approved.', true),
      (QuickConnectDenied(), 'not one of its users', false),
    ];
    for (final (failure, text, retry) in later) {
      testWidgets('after the code was shown: ${failure.runtimeType}', (
        tester,
      ) async {
        final (app, module) = await _open(tester);
        module.quick.answers.add(Err(failure));

        await _getCode(tester);
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();

        expect(find.textContaining(text), findsOneWidget);
        expect(find.text('490769'), findsNothing);
        expect(button('Get a new code'), retry ? findsOneWidget : findsNothing);
        final asked = module.quick.checks;
        await tester.pump(const Duration(seconds: 30));
        expect(module.quick.checks, asked);
        await app.stop(tester);
      });
    }

    testWidgets('a new code after an expired one', (tester) async {
      final (app, module) = await _open(tester);
      module.quick.answers.add(const Err(QuickConnectExpired()));
      await _getCode(tester);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();

      await tester.tap(button('Get a new code'));
      await tester.pump();
      await tester.pump();

      expect(find.text('490769'), findsOneWidget);
      expect(module.quick.starts, 2);
      await app.stop(tester);
    });

    testWidgets('when the server refuses the local network', (tester) async {
      final module = QuickModule();
      final (app, _) = await start(
        tester,
        module: module,
        permission: _Denied(),
      );
      await openForm(tester);
      await press(tester, find.text('Jellyfin Quick Connect'));
      await enter(tester, 'address', '192.168.1.10:5055');

      await _getCode(tester);
      expect(find.text('Allow local network access'), findsOneWidget);
      await tester.tap(button('Cancel').last);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('not allowed to use the local network'),
        findsOneWidget,
      );
      expect(module.quick.starts, 0);
      await press(tester, button('Close'));
      await app.stop(tester);
    });
  });

  group('a stored sign-in', () {
    testWidgets('is kept when the service is only renamed', (tester) async {
      final (app, module) = await _open(tester);
      module.quick.answers.add(const Ok(true));
      await _getCode(tester);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await press(tester, button('Test connection'));
      await press(tester, button('Add service'));
      final id = (await saved(app)).single.id;

      go(tester, editInstanceLocation(id));
      await tester.pumpAndSettle();

      expect(find.text('Signed in with Quick Connect'), findsOneWidget);
      await enter(tester, 'name', 'Seerr home');
      await press(tester, button('Save without testing'));
      final credential = await app.services.profiles.credential(id);
      expect(credential?.sessionCookie, _session);
      await app.stop(tester);
    });

    testWidgets('is not trusted for another address', (tester) async {
      final (app, module) = await _open(tester);
      module.quick.answers.add(const Ok(true));
      await _getCode(tester);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Signed in with Quick Connect'), findsOneWidget);

      await enter(tester, 'address', '192.168.1.11:5055');

      expect(find.text('Not signed in yet'), findsOneWidget);
      await app.stop(tester);
    });
  });

  group('readable', () {
    for (final (width, scale) in [(320.0, 1.0), (320.0, 3.0), (360.0, 2.0)]) {
      testWidgets('the code and the buttons fit at ${width}dp and ${scale}x', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final semantics = tester.ensureSemantics();
        final (app, _) = await _open(tester);

        await _getCode(tester);

        expect(tester.takeException(), isNull);
        final code = find.byKey(const ValueKey('quickConnectCode'));
        expect(code, findsOneWidget);
        final frame = find.ancestor(of: code, matching: find.byType(FittedBox));
        final shown = tester.getTopRight(code).dx - tester.getTopLeft(code).dx;
        expect(shown, lessThanOrEqualTo(tester.getSize(frame).width));
        expect(tester.getTopLeft(code).dx, greaterThanOrEqualTo(0));
        expect(tester.getTopRight(code).dx, lessThanOrEqualTo(width));
        expect(shown, greaterThan(width / 3));
        final spoken = tester.widget<Semantics>(
          find.ancestor(of: code, matching: find.byType(Semantics)).first,
        );
        expect(spoken.properties.label, 'Quick Connect code 4 9 0 7 6 9');
        expect(spoken.excludeSemantics, isTrue);
        expectTextFits(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(RichText),
          ),
        );
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await tester.tap(button('Cancel'));
        await tester.pumpAndSettle();
        semantics.dispose();
        await app.stop(tester);
      });
    }

    testWidgets('a failure fits at 300%', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      final (app, module) = await _open(tester);
      module.quick.started = const Err(QuickConnectUnavailable());

      await _getCode(tester);

      expect(tester.takeException(), isNull);
      expect(
        find.textContaining('Seerr could not start Quick Connect.'),
        findsOneWidget,
      );
      expectTextFits(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(RichText),
        ),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      semantics.dispose();
      await app.stop(tester);
    });
  });
}

class _Denied implements LocalNetworkPermission {
  @override
  Future<LocalNetworkPermissionState> status(String host) async =>
      LocalNetworkPermissionState.denied;

  @override
  Future<LocalNetworkPermissionState> request(String host) async =>
      LocalNetworkPermissionState.denied;
}
