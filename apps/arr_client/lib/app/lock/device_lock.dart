/// What app lock needs of the device (FR-063): its own authentication, hiding
/// the window from recent apps, and knowing how long the app was away.
library;

import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';

/// How asking the user to authenticate ended.
enum LockAnswer {
  /// The user is who may use the device.
  passed,

  /// Dismissed, or stopped by the system. Nothing to explain.
  cancelled,

  /// The device has no screen lock, so nothing can be asked.
  noScreenLock,

  /// Too many wrong attempts.
  tooManyAttempts,

  /// It could not be asked.
  failed,
}

/// The words of the system's authentication dialog.
typedef LockPrompt = ({String title, String reason});

/// The first Android version with app lock: 11 (API 30), where the screen lock
/// is asked for in a dialog of the system's. Before, it is a screen of its own,
/// which the system may destroy the app under, and the answer is then lost.
const minimumLockSdk = 30;

abstract interface class DeviceLock {
  /// Whether this device offers app lock, which is from Android 11. Where it
  /// does not, app lock is never on.
  Future<bool> isSupported();

  /// Asks for biometrics or the device's screen lock.
  Future<LockAnswer> authenticate(LockPrompt prompt);

  /// Ends the app that runs and starts it again, locked if app lock is on.
  Future<void> restart();

  /// With [on], the window is left out of recent apps and screenshots, and is
  /// covered from the moment the app is left until [uncover]. A started app is
  /// protected until told otherwise.
  Future<void> protect({required bool on});

  /// How long ago the app was first left since the last [uncover], including
  /// time the device slept; null if it is not known.
  Future<Duration?> awayFor();

  /// Removes the cover and, unless [keepTime], forgets when the app was left.
  /// Nothing happens while the app is not on screen.
  Future<void> uncover({bool keepTime = false});

  /// Puts the app in the background, keeping it as it is.
  Future<void> leave();
}

/// A device that can neither ask nor hide, as where the app has no screen.
final class NoDeviceLock implements DeviceLock {
  const NoDeviceLock();

  @override
  Future<bool> isSupported() async => false;

  @override
  Future<LockAnswer> authenticate(LockPrompt prompt) async => LockAnswer.failed;

  @override
  Future<void> restart() async {}

  @override
  Future<void> protect({required bool on}) async {}

  @override
  Future<Duration?> awayFor() async => null;

  @override
  Future<void> uncover({bool keepTime = false}) async {}

  @override
  Future<void> leave() async {}
}

/// [DeviceLock] on Android: local_auth, and `AppLockWindow.kt`.
final class SystemDeviceLock implements DeviceLock {
  const SystemDeviceLock();

  static const channel = MethodChannel('io.github.arrclient.app/lock');

  @override
  Future<bool> isSupported() async {
    final sdk = await channel.invokeMethod<int>('sdkInt');
    return sdk != null && sdk >= minimumLockSdk;
  }

  @override
  Future<LockAnswer> authenticate(LockPrompt prompt) async {
    try {
      // Biometrics or the device's PIN, pattern or password.
      final passed = await LocalAuthentication().authenticate(
        localizedReason: prompt.reason,
        authMessages: [
          AndroidAuthMessages(signInTitle: prompt.title, signInHint: ''),
        ],
        // Never `persistAcrossBackgrounding`: on a screen of its own for the
        // PIN, local_auth asks again on the way back from it, before the
        // answer, and the user is never let in.
        //
        // Known limit: asked for just as the app is left, AndroidX Biometric
        // 1.1 shows nothing and never answers, and local_auth takes no other
        // request until the app is started again. The lock screen, and the
        // setting, then offer to restart it.
      );
      return passed ? LockAnswer.passed : LockAnswer.cancelled;
    } on LocalAuthException catch (error) {
      return switch (error.code) {
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled ||
        LocalAuthExceptionCode.timeout ||
        LocalAuthExceptionCode.authInProgress => LockAnswer.cancelled,
        LocalAuthExceptionCode.noCredentialsSet => LockAnswer.noScreenLock,
        LocalAuthExceptionCode.temporaryLockout ||
        LocalAuthExceptionCode.biometricLockout => LockAnswer.tooManyAttempts,
        _ => LockAnswer.failed,
      };
    }
  }

  @override
  Future<void> restart() => channel.invokeMethod<void>('restart');

  @override
  Future<void> protect({required bool on}) =>
      channel.invokeMethod<void>('protect', on);

  @override
  Future<Duration?> awayFor() async {
    final millis = await channel.invokeMethod<int>('awayMillis');
    return millis == null ? null : Duration(milliseconds: millis);
  }

  @override
  Future<void> uncover({bool keepTime = false}) =>
      channel.invokeMethod<void>('uncover', keepTime);

  @override
  Future<void> leave() => channel.invokeMethod<void>('leave');
}
