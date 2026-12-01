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

abstract interface class DeviceLock {
  /// Asks for biometrics or the device's screen lock.
  Future<LockAnswer> authenticate(LockPrompt prompt);

  /// With [on], the window is left out of recent apps and screenshots, and is
  /// covered from the moment the app is left until [uncover]. A started app is
  /// protected until told otherwise.
  Future<void> protect({required bool on});

  /// How long ago the app was first left since the last [uncover], including
  /// time the device slept; null if it is not known.
  Future<Duration?> awayFor();

  /// Removes the cover and forgets when the app was left. Nothing happens while
  /// the app is not on screen.
  Future<void> uncover();

  /// Puts the app in the background, keeping it as it is.
  Future<void> leave();
}

/// A device that can neither ask nor hide, as where the app has no screen.
final class NoDeviceLock implements DeviceLock {
  const NoDeviceLock();

  @override
  Future<LockAnswer> authenticate(LockPrompt prompt) async => LockAnswer.failed;

  @override
  Future<void> protect({required bool on}) async {}

  @override
  Future<Duration?> awayFor() async => null;

  @override
  Future<void> uncover() async {}

  @override
  Future<void> leave() async {}
}

/// [DeviceLock] on Android: local_auth, and `AppLockWindow.kt`.
final class SystemDeviceLock implements DeviceLock {
  const SystemDeviceLock();

  static const channel = MethodChannel('io.github.arrclient.app/lock');

  @override
  Future<LockAnswer> authenticate(LockPrompt prompt) async {
    try {
      // Biometrics or the device's PIN, pattern or password.
      final passed = await LocalAuthentication().authenticate(
        localizedReason: prompt.reason,
        authMessages: [
          AndroidAuthMessages(signInTitle: prompt.title, signInHint: ''),
        ],
        // Never `persistAcrossBackgrounding`. Up to Android 9 the PIN is
        // asked on a screen of its own, and with that option local_auth asks
        // again as the app comes back from it, before the answer: app lock
        // then never lets the user in.
        //
        // Known limit without it: asked for just as the app is left, AndroidX
        // Biometric 1.1 shows nothing and never answers, and local_auth takes
        // no other request. The app stays locked, its button disabled, until
        // it is closed (swiped away from recent apps).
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
  Future<void> protect({required bool on}) =>
      channel.invokeMethod<void>('protect', on);

  @override
  Future<Duration?> awayFor() async {
    final millis = await channel.invokeMethod<int>('awayMillis');
    return millis == null ? null : Duration(milliseconds: millis);
  }

  @override
  Future<void> uncover() => channel.invokeMethod<void>('uncover');

  @override
  Future<void> leave() => channel.invokeMethod<void>('leave');
}
