/// What app lock needs of the device (FR-063): its own authentication, hiding
/// the window from recent apps, and knowing how long the app was away.
library;

import 'package:core/core.dart';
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
  /// Asks for biometrics or the device's screen lock. [change] is the setting
  /// being saved by it, if it is not to unlock.
  Future<LockAnswer> authenticate(LockPrompt prompt, {AppLock? change});

  /// The setting whose authentication was passed after the app that asked for
  /// it had been destroyed, to be saved by the one now started; null if none.
  Future<AppLock?> takePassedChange();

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
  Future<LockAnswer> authenticate(LockPrompt prompt, {AppLock? change}) async =>
      LockAnswer.failed;

  @override
  Future<AppLock?> takePassedChange() async => null;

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

/// [DeviceLock] on Android, with `AppLockWindow.kt`.
///
/// From Android 11 local_auth asks. Before, the screen lock is a screen of its
/// own, over which the system may destroy the app: `ScreenLockQuestion.kt` asks
/// there, and keeps the answer for the app started again.
final class SystemDeviceLock implements DeviceLock {
  const SystemDeviceLock();

  static const channel = MethodChannel('io.github.arrclient.app/lock');

  @override
  Future<LockAnswer> authenticate(LockPrompt prompt, {AppLock? change}) async {
    final own = await channel.invokeMethod<String>('confirm', {
      'title': prompt.title,
      'reason': prompt.reason,
      'change': change == null
          ? null
          : '${change.enabled}:${change.delaySeconds}',
    });
    return switch (own) {
      'passed' => LockAnswer.passed,
      'cancelled' => LockAnswer.cancelled,
      'noScreenLock' => LockAnswer.noScreenLock,
      'system' => _askSystemDialog(prompt),
      _ => LockAnswer.failed,
    };
  }

  @override
  Future<AppLock?> takePassedChange() async {
    final change = await channel.invokeMethod<String>('passedChange');
    if (change?.split(':') case [final enabled, final delay]
        when enabled == 'true' || enabled == 'false') {
      final seconds = int.tryParse(delay);
      if (seconds != null && seconds >= 0) {
        return AppLock(enabled: enabled == 'true', delaySeconds: seconds);
      }
    }
    return null;
  }

  @override
  Future<void> restart() => channel.invokeMethod<void>('restart');

  Future<LockAnswer> _askSystemDialog(LockPrompt prompt) async {
    try {
      // Biometrics or the device's PIN, pattern or password.
      final passed = await LocalAuthentication().authenticate(
        localizedReason: prompt.reason,
        authMessages: [
          AndroidAuthMessages(signInTitle: prompt.title, signInHint: ''),
        ],
        // Never `persistAcrossBackgrounding`: where the PIN has a screen of
        // its own, local_auth then asks again on the way back from it, before
        // the answer, and the user is never let in.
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
