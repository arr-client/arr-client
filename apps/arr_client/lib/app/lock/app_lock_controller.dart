library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import 'device_lock.dart';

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

  var _departures = 0;

  Completer<void>? _waiting;

  bool get obscured => _setting.enabled && (_locked || _away);

  bool get enabled => _setting.enabled;

  bool get locked => _setting.enabled && _locked;

  bool get asking => _asking;

  bool get waiting => _asking && _foreground;

  LockAnswer? get answer => _answer;

  Future<void> get unlocked =>
      obscured ? (_waiting ??= Completer()).future : Future.value();

  bool get supported => _supported;

  Future<bool> checkSupported() async {
    try {
      return await _device.isSupported();
    } catch (error) {
      _warn('Support for app lock could not be read', error);
      return false;
    }
  }

  void start(AppLock setting, {required bool supported}) {
    _supported = supported;
    _setting = supported ? setting : const AppLock();
    _locked = _setting.enabled;
    _promptDue = _locked;
    unawaited(_protect(_setting.enabled));
  }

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

  void leftScreen() {
    if (!_foreground) return;
    _foreground = false;
    _departures++;
    if (!_setting.enabled) return;
    _away = true;
    if (_locked && !_asking) _promptDue = true;
    _changed();
  }

  Future<void> returned() async {
    _foreground = true;
    if (_asking) {
      _changed();
    } else {
      await _decide();
    }
  }

  bool takePrompt() {
    if (!locked || _away || _asking || !_promptDue || !_foreground) {
      return false;
    }
    _promptDue = false;
    return true;
  }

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
      _locked = false;
      _away = false;
      _promptDue = false;
      _changed();
    } else {
      if (_foreground) await _decide();
      _changed();
    }
    return answer;
  }

  Future<void> restart() async {
    try {
      await _device.restart();
    } catch (error) {
      _warn('The app could not be restarted', error);
    }
  }

  Future<void> uncover() async {
    if (!_foreground || (_away && !_asking)) return;
    try {
      await _device.uncover(keepTime: _away);
    } catch (error) {
      _warn('The app lock cover could not be removed', error);
    }
  }

  Future<void> leave() async {
    try {
      await _device.leave();
    } catch (error) {
      _warn('The app could not be put in the background', error);
    }
  }

  Future<void> _decide() async {
    if (_away && !_locked) {
      final departure = _departures;
      Duration? away;
      try {
        away = await _device.awayFor();
      } catch (error) {
        _warn('The time away is not known', error);
      }
      if (departure != _departures || !_foreground || _asking || !_away) return;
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

  void _warn(String message, Object error) =>
      _log.log(LogLevel.warning, '$message (${error.runtimeType})');
}
