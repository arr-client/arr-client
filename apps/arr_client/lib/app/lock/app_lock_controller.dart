/// Whether the app may be seen and used (spec story 13, scenario 3).
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import 'device_lock.dart';

/// The state of app lock. The app has one; `LockGate` shows it and tells it of
/// the app's lifecycle.
///
/// With app lock on, the app starts locked, and is locked again when it was
/// away (not on screen) for at least the chosen delay. From the moment it is
/// left until that is decided it is [obscured] too. Only authentication, or
/// turning app lock off, unlocks it.
final class AppLockController extends ChangeNotifier {
  AppLockController(this._device, this._log);

  final DeviceLock _device;
  final DiagnosticLog _log;

  AppLock _setting = const AppLock();
  var _supported = false;
  var _locked = false;
  var _away = false;
  var _foreground = true;
  var _asking = false;
  var _promptDue = false;
  LockAnswer? _answer;

  /// Counts the times the app was left, so that a decision about one absence
  /// is not taken for the next.
  var _departures = 0;

  Completer<void>? _waiting;

  /// Whether nothing of the app may be shown or used.
  bool get obscured => _setting.enabled && (_locked || _away);

  /// Whether the user has to authenticate.
  bool get locked => _setting.enabled && _locked;

  /// Whether an authentication is under way.
  bool get asking => _asking;

  /// Whether the app is on screen with a question still unanswered, which the
  /// system's own dialog or screen would cover. Seen otherwise, the answer may
  /// never come.
  bool get waiting => _asking && _foreground;

  /// How the last authentication of the current lock ended; null before one,
  /// and while asking.
  LockAnswer? get answer => _answer;

  /// Completes once the app is not [obscured]. What comes from outside, and
  /// what would open something over the app, waits for this.
  Future<void> get unlocked =>
      obscured ? (_waiting ??= Completer()).future : Future.value();

  /// Whether the device offers app lock. Where it does not, app lock is never
  /// on, whatever is saved.
  bool get supported => _supported;

  /// Asks the device whether it offers app lock. Not supported if that fails.
  Future<bool> checkSupported() async {
    try {
      return await _device.isSupported();
    } catch (error) {
      _warn('Support for app lock could not be read', error);
      return false;
    }
  }

  /// Takes the saved [setting] at the start of the app: locked, if on. Call
  /// once, before anything of the app is shown. Without [supported] the setting
  /// is ignored: app lock is off.
  void start(AppLock setting, {required bool supported}) {
    _supported = supported;
    _setting = supported ? setting : const AppLock();
    _locked = _setting.enabled;
    _promptDue = _locked;
    unawaited(_protect(_setting.enabled));
  }

  /// Follows a change of the setting. Turning app lock on does not lock: the
  /// user has just authenticated to do it.
  void configure(AppLock setting) {
    if (!_supported || setting == _setting) return;
    final switched = setting.enabled != _setting.enabled;
    _setting = setting;
    if (!setting.enabled) {
      _locked = false;
      _away = false;
      _promptDue = false;
    }
    if (switched) unawaited(_protect(setting.enabled));
    _changed();
  }

  /// The app is no longer on screen.
  void leftScreen() {
    if (!_foreground) return;
    _foreground = false;
    _departures++;
    if (!_setting.enabled) return;
    _away = true;
    // Left while the system asks, as by its screen for a PIN, is not a reason
    // to ask again once that was dismissed.
    if (_locked && !_asking) _promptDue = true;
    _changed();
  }

  /// The app is on screen and has the input focus.
  Future<void> returned() async {
    _foreground = true;
    // What is being asked decides when it ends.
    if (_asking) {
      _changed();
    } else {
      await _decide();
    }
  }

  /// Whether the user should now be asked without having to say so: once for
  /// each time the app starts or comes back locked.
  bool takePrompt() {
    if (!locked || _away || _asking || !_promptDue || !_foreground) {
      return false;
    }
    _promptDue = false;
    return true;
  }

  /// Asks the user to authenticate, to unlock the app or to change app lock.
  /// Passing unlocks. [LockAnswer.cancelled] if already asking.
  Future<LockAnswer> authenticate(LockPrompt prompt) async {
    if (_asking) return LockAnswer.cancelled;
    _asking = true;
    _answer = null;
    _changed();
    var answer = LockAnswer.failed;
    try {
      answer = await _device.authenticate(prompt);
    } catch (error) {
      _warn('Authentication could not be asked', error);
    }
    _asking = false;
    _answer = answer;
    if (answer == LockAnswer.passed) {
      // Also of an absence that the system's own screen made.
      _locked = false;
      _away = false;
      _promptDue = false;
      _changed();
    } else {
      // An absence while asking counts after all.
      if (_foreground) await _decide();
      _changed();
    }
    return answer;
  }

  /// Starts the app again, which is the way out of a question that is never
  /// answered. It unlocks nothing: with app lock on, the app starts locked.
  Future<void> restart() async {
    try {
      await _device.restart();
    } catch (error) {
      _warn('The app could not be restarted', error);
    }
  }

  /// Removes the device's cover, once what may be seen is drawn.
  Future<void> uncover() async {
    // Away and not asking: not yet decided what may be seen. While asking it
    // is the lock's own screen, which must be in reach.
    if (!_foreground || (_away && !_asking)) return;
    try {
      await _device.uncover(keepTime: _away);
    } catch (error) {
      _warn('The app lock cover could not be removed', error);
    }
  }

  /// Puts the app in the background.
  Future<void> leave() async {
    try {
      await _device.leave();
    } catch (error) {
      _warn('The app could not be put in the background', error);
    }
  }

  /// Decides whether the absence that has ended locks the app.
  Future<void> _decide() async {
    if (_away && !_locked) {
      final departure = _departures;
      Duration? away;
      try {
        away = await _device.awayFor();
      } catch (error) {
        _warn('The time away is not known', error);
      }
      // Left again, or decided otherwise meanwhile.
      if (departure != _departures || !_foreground || _asking || !_away) return;
      // Not known counts as long enough.
      if (away == null || away >= Duration(seconds: _setting.delaySeconds)) {
        _locked = true;
        _promptDue = true;
        _answer = null;
      }
    }
    _away = false;
    _changed();
  }

  Future<void> _protect(bool on) async {
    try {
      await _device.protect(on: on);
    } catch (error) {
      _warn('The window could not be protected', error);
    }
  }

  void _changed() {
    if (!obscured) {
      _waiting?.complete();
      _waiting = null;
    }
    notifyListeners();
  }

  // The type only, as everywhere in the log.
  void _warn(String message, Object error) =>
      _log.log(LogLevel.warning, '$message (${error.runtimeType})');
}
