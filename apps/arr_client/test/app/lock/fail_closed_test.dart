/// That only a pass lets in: whatever else the device answers, throws or does
/// meanwhile leaves the app locked.
library;

import 'dart:async';

import 'package:arr_client/app/lock/app_lock_controller.dart';
import 'package:arr_client/app/lock/device_lock.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';

import '../support.dart';

const _prompt = (title: 'Unlock', reason: 'Confirm');
const _on = AppLock(enabled: true, delaySeconds: 60);

/// What local_auth answers: whatever [answer] returns or throws.
class _LocalAuth extends LocalAuthPlatform {
  _LocalAuth(this.answer);

  final Future<bool> Function() answer;

  @override
  Future<bool> authenticate({
    required String localizedReason,
    required Iterable<AuthMessages> authMessages,
    AuthenticationOptions options = const AuthenticationOptions(),
  }) => answer();
}

/// local_auth answers with [answer].
void _device(Future<bool> Function() answer) {
  final before = LocalAuthPlatform.instance;
  LocalAuthPlatform.instance = _LocalAuth(answer);
  addTearDown(() => LocalAuthPlatform.instance = before);
}

/// A device whose time away is known only when the test says.
class _SlowDevice extends FakeDeviceLock {
  final reading = <Completer<Duration?>>[];

  /// Whether each uncovering kept the time the app was left.
  final kept = <bool>[];

  @override
  Future<Duration?> awayFor() {
    reading.add(Completer());
    return reading.last.future;
  }

  @override
  Future<void> uncover({bool keepTime = false}) async {
    kept.add(keepTime);
    await super.uncover(keepTime: keepTime);
  }
}

class _Unsure extends FakeDeviceLock {
  @override
  Future<bool> isSupported() async => throw PlatformException(code: 'x');
}

AppLockController _locked(DeviceLock device) {
  final lock = AppLockController(device, DiagnosticLog())
    ..start(_on, supported: true);
  addTearDown(lock.dispose);
  return lock;
}

/// A lock that has been passed once.
Future<(AppLockController, _SlowDevice)> _passed() async {
  final device = _SlowDevice()..next = LockAnswer.passed;
  final lock = _locked(device);
  await lock.authenticate(_prompt);
  expect(lock.obscured, isFalse);
  device.next = null;
  return (lock, device);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('local_auth passes only by returning true', () async {
    _device(() async => true);
    expect(
      await const SystemDeviceLock().authenticate(_prompt),
      LockAnswer.passed,
    );
    _device(() async => false);
    expect(
      await const SystemDeviceLock().authenticate(_prompt),
      LockAnswer.cancelled,
    );
  });

  test('no failure of local_auth passes', () async {
    for (final code in LocalAuthExceptionCode.values) {
      _device(() async => throw LocalAuthException(code: code));
      expect(
        await const SystemDeviceLock().authenticate(_prompt),
        switch (code) {
          LocalAuthExceptionCode.userCanceled ||
          LocalAuthExceptionCode.systemCanceled ||
          LocalAuthExceptionCode.timeout ||
          LocalAuthExceptionCode.authInProgress => LockAnswer.cancelled,
          LocalAuthExceptionCode.noCredentialsSet => LockAnswer.noScreenLock,
          LocalAuthExceptionCode.temporaryLockout ||
          LocalAuthExceptionCode.biometricLockout => LockAnswer.tooManyAttempts,
          _ => LockAnswer.failed,
        },
        reason: code.name,
      );
    }
  });

  test('an authentication that throws leaves the app locked', () async {
    for (final (thrown, answer) in <(String, Future<bool> Function())>[
      ('platform', () async => throw PlatformException(code: 'x')),
      ('missing plugin', () async => throw MissingPluginException()),
      ('state', () async => throw StateError('x')),
    ]) {
      _device(answer);
      final lock = _locked(const SystemDeviceLock());

      expect(await lock.authenticate(_prompt), LockAnswer.failed);

      expect(lock.locked, isTrue, reason: thrown);
      expect(lock.asking, isFalse);
    }
  });

  test('where app lock is not offered it is off, whatever is saved', () async {
    final device = FakeDeviceLock();
    final lock = AppLockController(device, DiagnosticLog())
      ..start(_on, supported: false);
    addTearDown(lock.dispose);

    expect(lock.supported, isFalse);
    expect(lock.locked, isFalse);
    expect(lock.obscured, isFalse);
    lock.configure(_on);
    lock.leftScreen();
    await lock.returned();
    expect(lock.obscured, isFalse);
    expect(lock.takePrompt(), isFalse);
    expect(device.protected, isFalse);
  });

  test('a device that cannot say if it offers app lock does not', () async {
    final lock = AppLockController(_Unsure(), DiagnosticLog());
    addTearDown(lock.dispose);
    expect(await lock.checkSupported(), isFalse);
  });

  test('a time away read for an earlier absence is not used', () async {
    final (lock, device) = await _passed();
    lock.leftScreen();
    final first = lock.returned();
    // Left and back again before the first reading arrives.
    lock.leftScreen();
    final second = lock.returned();

    device.reading[0].complete(Duration.zero);
    await first;
    expect(lock.obscured, isTrue);

    device.reading[1].complete(const Duration(hours: 1));
    await second;
    expect(lock.locked, isTrue);
  });

  test('nothing is uncovered off screen, or before it is decided', () async {
    final (lock, device) = await _passed();

    lock.leftScreen();
    await lock.uncover();
    expect(device.uncovered, 0);

    final returned = lock.returned();
    await lock.uncover();
    expect(device.uncovered, 0);

    device.reading.single.complete(Duration.zero);
    await returned;
    await lock.uncover();
    expect(device.kept, [false]);

    // Off screen with app lock off, where nothing is ever away.
    lock
      ..configure(const AppLock())
      ..leftScreen();
    await lock.uncover();
    expect(device.uncovered, 1);
  });

  test('the cover goes while a question waits, the time kept', () async {
    final (lock, device) = await _passed();
    unawaited(lock.authenticate(_prompt));
    lock.leftScreen();
    await lock.uncover();
    expect(device.uncovered, 0);

    await lock.returned();
    await lock.uncover();

    expect(device.kept, [true]);
    expect(lock.obscured, isTrue);
  });

  test('a second question is not asked while one is', () async {
    final device = FakeDeviceLock();
    final lock = _locked(device);
    final first = lock.authenticate(_prompt);

    expect(await lock.authenticate(_prompt), LockAnswer.cancelled);

    expect(device.asked, hasLength(1));
    expect(lock.asking, isTrue);
    expect(lock.locked, isTrue);
    device.answer(LockAnswer.passed);
    expect(await first, LockAnswer.passed);
    expect(lock.locked, isFalse);
  });
}
