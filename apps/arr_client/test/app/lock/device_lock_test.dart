/// [SystemDeviceLock] over a stand-in for what local_auth does on Android.
library;

import 'dart:async';

import 'package:arr_client/app/lock/app_lock_controller.dart';
import 'package:arr_client/app/lock/device_lock.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';

/// As local_auth_android 2 with AndroidX Biometric 1.1: a dialog asked for
/// after the app has saved its state is never shown and never answers, and no
/// other request is taken until it has answered. Only a request that persists
/// across backgrounding is shown again when the app is back.
class _Android extends LocalAuthPlatform {
  var onScreen = true;

  Completer<bool>? _asking;
  var _persists = false;

  /// How many dialogs were shown.
  var shown = 0;

  Completer<bool>? _dialog;

  void resume() {
    onScreen = true;
    if (_asking != null && _persists) _show();
  }

  /// The user passes the dialog on screen.
  void pass() {
    _dialog!.complete(true);
    _dialog = null;
  }

  void _show() {
    shown++;
    final asking = _asking!;
    _dialog = Completer()
      ..future.then((passed) {
        _asking = null;
        asking.complete(passed);
      });
  }

  @override
  Future<bool> authenticate({
    required String localizedReason,
    required Iterable<AuthMessages> authMessages,
    AuthenticationOptions options = const AuthenticationOptions(),
  }) {
    if (_asking != null) {
      throw const LocalAuthException(
        code: LocalAuthExceptionCode.authInProgress,
      );
    }
    final asking = _asking = Completer();
    _persists = options.stickyAuth;
    if (onScreen) _show();
    return asking.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a dialog asked for as the app was left comes up on return', () async {
    final android = _Android();
    final before = LocalAuthPlatform.instance;
    LocalAuthPlatform.instance = android;
    addTearDown(() => LocalAuthPlatform.instance = before);
    final lock = AppLockController(const SystemDeviceLock(), DiagnosticLog())
      ..start(const AppLock(enabled: true));
    addTearDown(lock.dispose);
    const prompt = (title: 'Unlock', reason: 'Confirm');

    // Left between asking and the dialog.
    android.onScreen = false;
    final answer = lock.authenticate(prompt);
    lock.leftScreen();
    expect(android.shown, 0);

    android.resume();
    await lock.returned();

    // Shown, and nothing unlocked by getting there.
    expect(android.shown, 1);
    expect(lock.locked, isTrue);

    android.pass();
    expect(await answer, LockAnswer.passed);
    expect(lock.locked, isFalse);
  });
}
