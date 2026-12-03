/// [SystemDeviceLock] in the running app, over a stand-in for local_auth.
library;

import 'dart:async';

import 'package:arr_client/app/lock/device_lock.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';
import 'package:material_ui/material_ui.dart';

import '../navigation_test.dart' show open, usePhone;
import '../support.dart';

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

void main() {
  testWidgets('local_auth with a PIN screen of its own is passed once', (
    tester,
  ) async {
    usePhone(tester);
    final android = _Android9(tester);
    final before = LocalAuthPlatform.instance;
    LocalAuthPlatform.instance = android;
    addTearDown(() => LocalAuthPlatform.instance = before);
    // The window: Android 11 or later, every absence is known, and shorter
    // than any delay but "Immediately".
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemDeviceLock.channel,
      (call) async => switch (call.method) {
        'sdkInt' => 36,
        'awayMillis' => 100,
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

  test('the window says what the Android version offers', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemDeviceLock.channel, null),
    );
    for (final (sdk, supported) in [
      (26, false),
      (29, false),
      (30, true),
      (36, true),
      (null, false),
    ]) {
      messenger.setMockMethodCallHandler(
        SystemDeviceLock.channel,
        (call) async => call.method == 'sdkInt' ? sdk : null,
      );
      expect(
        await const SystemDeviceLock().isSupported(),
        supported,
        reason: 'API $sdk',
      );
    }
  });
}
