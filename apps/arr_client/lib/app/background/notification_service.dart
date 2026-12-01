import 'dart:async';
import 'dart:ui';

import 'package:core/core.dart';

import 'device_notifications.dart';
import 'notice_wording.dart';
import 'notification_target.dart';
import 'periodic_check.dart';

/// The notifications of the running app: the permission, the subscriptions
/// through [engine], what a tap opens, and what the engine and the scheduler
/// have to be told of changes. The app has one.
///
/// The background check is scheduled while [NotificationEngine.watchAnyToCheck]
/// says there is something to check, also at every launch, as the system may
/// have dropped it. An instance that comes into use, by a switch of profile or
/// by being enabled, starts from its current state.
final class NotificationService {
  NotificationService({
    required this._device,
    required this._periodic,
    required this.engine,
    required this._registry,
    required this._log,
  });

  final DeviceNotifications _device;
  final PeriodicCheck _periodic;
  final InstanceRegistry _registry;
  final Logger _log;

  /// What subscribing and unsubscribing go through.
  final NotificationEngine engine;

  StreamSubscription<ProfileScope?>? _scopes;
  StreamSubscription<bool>? _any;

  /// The scope last seen; a switch has none in between.
  ProfileScope? _seen;

  /// One change of the schedule at a time, so that the last one holds.
  Future<void> _scheduling = Future.value();

  void Function(String location)? _open;
  var _launchRead = false;

  /// Follows later changes. Call once, after the registry has started.
  void start() {
    _seen = _registry.scope;
    _scopes = _registry.changes.listen(_onScope);
    _any = engine.watchAnyToCheck().listen(
      _onAnyToCheck,
      onError: (Object error) =>
          _warn('The subscriptions could not be read', error),
    );
  }

  /// Whether the user lets the app show notifications.
  Future<bool> allowed() => _device.allowed();

  /// Asks for that, which only a subscription should lead to: they are off until
  /// then.
  Future<bool> requestPermission() => _device.requestPermission();

  /// The system's notification settings of the app.
  Future<void> openSettings() => _device.openSettings();

  /// Tells [open] the location of every notification tapped from now on, and of
  /// the one that started the app. Also makes the channels, so that the
  /// system's settings list them.
  Future<void> openTaps(void Function(String location) open) async {
    _open = open;
    try {
      await _device.initialize(onTap: _onTap);
      await _device.createChannels(
        channelTexts(notificationStrings(PlatformDispatcher.instance.locales)),
      );
      if (_launchRead) return;
      _launchRead = true;
      if (await _device.launchPayload() case final payload?) _onTap(payload);
    } catch (error) {
      _warn('Notifications could not be set up', error);
    }
  }

  /// Opens nothing more.
  void closeTaps() => _open = null;

  Future<void> close() async {
    _open = null;
    await _scopes?.cancel();
    await _any?.cancel();
    await _scheduling;
  }

  void _onTap(String payload) {
    if (payloadLocation(payload) case final location?) _open?.call(location);
  }

  void _onScope(ProfileScope? scope) {
    if (scope == null) return;
    final before = _seen;
    _seen = scope;
    // The first scope of a launch goes on from where the last one was.
    if (before == null) return;
    final same = before.profileId == scope.profileId;
    final fresh = [
      for (final active in scope.instances)
        if (!same || before.instance(active.instance.id) == null) active,
    ];
    if (fresh.isNotEmpty) unawaited(_initialise(fresh));
  }

  Future<void> _initialise(List<ActiveInstance> instances) async {
    try {
      await engine.initialise(instances);
    } catch (error) {
      _warn('Notifications could not start over', error);
    }
  }

  void _onAnyToCheck(bool any) {
    _scheduling = _scheduling.then((_) => _schedule(any));
  }

  Future<void> _schedule(bool any) async {
    try {
      await (any ? _periodic.schedule() : _periodic.cancel());
    } catch (error) {
      _warn('The background check could not be scheduled', error);
    }
  }

  // The type only: the text of an error may quote an address or a secret.
  void _warn(String message, Object error) =>
      _log.log(LogLevel.warning, '$message (${error.runtimeType})');
}
