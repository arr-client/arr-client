/// [SystemDeviceLock] in the running app, over stand-ins for the two ways of
/// asking: the screen of its own that `ScreenLockQuestion.kt` opens, and
/// local_auth.
library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/app/lock/device_lock.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';
import 'package:material_ui/material_ui.dart';

import '../navigation_test.dart' show open, usePhone;
import '../support.dart';

/// What `ScreenLockQuestion.kt` does: asks on a screen over the app, answers
/// whoever asked, and keeps the answer if the app was destroyed meanwhile.
class _OwnScreen {
  _OwnScreen(this.tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemDeviceLock.channel,
      _handle,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemDeviceLock.channel,
        null,
      ),
    );
  }

  final WidgetTester tester;

  /// How many screens were opened.
  var screens = 0;

  Completer<String>? _waiting;
  String? _change;
  String? _held;

  Future<Object?> _handle(MethodCall call) async {
    switch (call.method) {
      case 'confirm':
        final change = (call.arguments as Map)['change'] as String?;
        if (change == null) {
          if (_held case final held?) {
            _held = null;
            return held;
          }
        }
        _held = null;
        _change = change;
        screens++;
        return (_waiting = Completer()).future;
      case 'passedChange':
        final change = _change;
        if (_held != 'passed' || change == null) return null;
        _held = _change = null;
        return change;
      case 'awayMillis':
        return 100;
    }
    return null;
  }

  /// The user answers while the app is there.
  Future<void> answer(String word) async {
    await returnToApp(tester);
    _waiting!.complete(word);
    _waiting = null;
    await tester.pumpAndSettle();
  }

  /// The user answers after the system destroyed the app under the screen.
  void answerToNoOne(String word) {
    _waiting = null;
    _held = word;
  }
}

/// local_auth_android 2 with the PIN screen as a separate activity: the app
/// leaves the screen while it is asked. A request that persists across
/// backgrounding is made again as the app comes back, whether or not the answer
/// is still to come, which puts another PIN screen over the app once that
/// answer has arrived.
class _Android9 extends LocalAuthPlatform {
  _Android9(this.tester);

  final WidgetTester tester;

  /// How many PIN screens were opened.
  var screens = 0;

  /// Whether one is over the app.
  var covering = false;

  Completer<bool>? _answer;
  var _persists = false;

  @override
  Future<bool> authenticate({
    required String localizedReason,
    required Iterable<AuthMessages> authMessages,
    AuthenticationOptions options = const AuthenticationOptions(),
  }) {
    _persists = options.stickyAuth;
    return (_answer = Completer()).future;
  }

  /// The PIN screen of what was asked comes up over the app.
  Future<void> comesUp() async {
    expect(_answer, isNotNull, reason: 'nothing was asked');
    await _cover();
  }

  Future<void> _cover() async {
    screens++;
    covering = true;
    await leaveApp(tester);
  }

  /// The user enters the PIN: the app comes back, and the answer follows.
  Future<void> enterPin() async {
    expect(covering, isTrue);
    covering = false;
    await returnToApp(tester);
    final answer = _answer!;
    _answer = null;
    answer.complete(true);
    await tester.pumpAndSettle();
    // The request made again on the way back, before the answer.
    if (_persists) await _cover();
  }
}

Future<void> _lifecycle(
  WidgetTester tester,
  List<AppLifecycleState> states,
) async {
  for (final state in states) {
    tester.binding.handleAppLifecycleStateChanged(state);
    await tester.pump();
  }
}

Future<void> leaveApp(WidgetTester tester) => _lifecycle(tester, [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
]);

Future<void> returnToApp(WidgetTester tester) async {
  await _lifecycle(tester, [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]);
  await tester.pumpAndSettle();
}

Future<void> _toAppLock(WidgetTester tester) async {
  await open(tester, 'More');
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.text('App lock'),
    100,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.ensureVisible(find.text('App lock'));
  await tester.pumpAndSettle();
}

/// An app on what an earlier one saved, as after the system destroyed it.
Future<TestApp> _startOn(WidgetTester tester, File file) async {
  final app = await TestApp.start(
    tester,
    database: NativeDatabase(file),
    device: const SystemDeviceLock(),
  );
  await app.pump(tester);
  return app;
}

File _database(String name) {
  final directory = Directory('build/test-lock')..createSync(recursive: true);
  final file = File('${directory.path}/$name.sqlite');
  if (file.existsSync()) file.deleteSync();
  addTearDown(() {
    if (file.existsSync()) file.deleteSync();
  });
  return file;
}

const _locked = 'arr-client is locked';

void main() {
  group('the app destroyed under the PIN screen', () {
    Future<(_OwnScreen, File)> askedToUnlock(
      WidgetTester tester,
      String name,
    ) async {
      usePhone(tester);
      final screen = _OwnScreen(tester);
      final file = _database(name);
      final saved = await _startOn(tester, file);
      await saved.services.preferences.setAppLock(const AppLock(enabled: true));
      await saved.stop(tester);

      final app = await _startOn(tester, file);
      expect(screen.screens, 1);
      await leaveApp(tester);
      await app.stop(tester);
      return (screen, file);
    }

    testWidgets('lets in who passed it, without asking again', (tester) async {
      final (screen, file) = await askedToUnlock(tester, 'passed');

      screen.answerToNoOne('passed');
      await returnToApp(tester);
      final app = await _startOn(tester, file);

      expect(screen.screens, 1);
      expect(find.text(_locked), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('stays locked if it was dismissed, without asking again', (
      tester,
    ) async {
      final (screen, file) = await askedToUnlock(tester, 'dismissed');

      screen.answerToNoOne('cancelled');
      await returnToApp(tester);
      final app = await _startOn(tester, file);

      expect(screen.screens, 1);
      expect(find.text(_locked), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      await tester.tap(find.text('Unlock'));
      await tester.pump();
      expect(screen.screens, 2);
      await leaveApp(tester);
      await screen.answer('passed');
      expect(find.byType(NavigationBar), findsOneWidget);
      await app.stop(tester);
    });

    // The native side answers "cancelled" to a pass that comes too long after
    // the question, whether the app is waiting or was started again for it.
    testWidgets('a pass that came too late leaves a waiting app locked', (
      tester,
    ) async {
      usePhone(tester);
      final screen = _OwnScreen(tester);
      final file = _database('late-waiting');
      final saved = await _startOn(tester, file);
      await saved.services.preferences.setAppLock(const AppLock(enabled: true));
      await saved.stop(tester);
      final app = await _startOn(tester, file);
      await leaveApp(tester);

      await screen.answer('cancelled');

      expect(screen.screens, 1);
      expect(find.text(_locked), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      await app.stop(tester);
    });

    testWidgets('a change that came too late is not saved', (tester) async {
      usePhone(tester);
      final screen = _OwnScreen(tester);
      final app = await _startOn(tester, _database('late-change'));
      await _toAppLock(tester);
      await tester.tap(find.text('App lock'));
      await tester.pump();
      await leaveApp(tester);

      await screen.answer('cancelled');

      expect((await app.services.preferences.read()).appLock, const AppLock());
      expect(find.text(_locked), findsNothing);
      await app.stop(tester);
    });

    testWidgets('saves the change that was passed', (tester) async {
      usePhone(tester);
      final screen = _OwnScreen(tester);
      final file = _database('change');
      var app = await _startOn(tester, file);
      await _toAppLock(tester);
      await tester.tap(find.text('App lock'));
      await tester.pump();
      await leaveApp(tester);
      await app.stop(tester);

      screen.answerToNoOne('passed');
      await returnToApp(tester);
      app = await _startOn(tester, file);

      expect(screen.screens, 1);
      expect(
        (await app.services.preferences.read()).appLock,
        const AppLock(enabled: true),
      );
      expect(find.text(_locked), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('does not save a change that was dismissed', (tester) async {
      usePhone(tester);
      final screen = _OwnScreen(tester);
      final file = _database('no-change');
      var app = await _startOn(tester, file);
      await _toAppLock(tester);
      await tester.tap(find.text('App lock'));
      await tester.pump();
      await leaveApp(tester);
      await app.stop(tester);

      screen.answerToNoOne('cancelled');
      await returnToApp(tester);
      app = await _startOn(tester, file);

      expect(screen.screens, 1);
      expect((await app.services.preferences.read()).appLock, const AppLock());
      expect(find.byType(NavigationBar), findsOneWidget);
      await app.stop(tester);
    });
  });

  testWidgets('local_auth with a PIN screen of its own is passed once', (
    tester,
  ) async {
    usePhone(tester);
    final android = _Android9(tester);
    final before = LocalAuthPlatform.instance;
    LocalAuthPlatform.instance = android;
    addTearDown(() => LocalAuthPlatform.instance = before);
    // The window: every absence is known, and shorter than any delay but
    // "Immediately".
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemDeviceLock.channel,
      (call) async => switch (call.method) {
        'awayMillis' => 100,
        // From Android 11, the system's dialog through local_auth.
        'confirm' => 'system',
        _ => null,
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemDeviceLock.channel,
        null,
      ),
    );
    final app = await TestApp.start(tester, device: const SystemDeviceLock());
    await app.pump(tester);
    await _toAppLock(tester);

    // Turning it on.
    await tester.tap(find.text('App lock'));
    await tester.pump();
    await android.comesUp();
    await android.enterPin();

    expect(android.screens, 1);
    expect(android.covering, isFalse);
    expect(
      (await app.services.preferences.read()).appLock,
      const AppLock(enabled: true),
    );
    expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);

    // Left and opened again, with the delay "Immediately".
    await leaveApp(tester);
    await returnToApp(tester);
    expect(find.text('arr-client is locked'), findsOneWidget);
    await android.comesUp();
    await android.enterPin();

    expect(android.screens, 2);
    expect(android.covering, isFalse);
    expect(find.text('arr-client is locked'), findsNothing);
    expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);
    await app.stop(tester);
  });
}
