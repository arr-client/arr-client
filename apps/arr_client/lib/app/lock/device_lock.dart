library;

import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';

enum LockAnswer { passed, cancelled, noScreenLock, tooManyAttempts, failed }

typedef LockPrompt = ({String title, String reason});

const minimumLockSdk = 30;

abstract interface class DeviceLock {
  Future<bool> isSupported();

  Future<LockAnswer> authenticate(LockPrompt prompt);

  Future<void> restart();

  Future<void> protect({required bool on});

  Future<Duration?> awayFor();

  Future<void> uncover({bool keepTime = false});

  Future<void> leave();
}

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
      final passed = await LocalAuthentication().authenticate(
        localizedReason: prompt.reason,
        authMessages: [
          AndroidAuthMessages(signInTitle: prompt.title, signInHint: ''),
        ],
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
