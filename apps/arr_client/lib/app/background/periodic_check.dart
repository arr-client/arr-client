import 'package:workmanager/workmanager.dart';

import 'background_dispatcher.dart';

/// Has the system run the background check now and then.
abstract interface class PeriodicCheck {
  /// Starts it, or leaves it running as it was scheduled.
  Future<void> schedule();

  /// Stops it.
  Future<void> cancel();
}

/// Nothing is ever run.
final class NoPeriodicCheck implements PeriodicCheck {
  const NoPeriodicCheck();

  @override
  Future<void> schedule() async {}

  @override
  Future<void> cancel() async {}
}

/// [PeriodicCheck] with a periodic task of Android's WorkManager (research
/// R12): at most every 15 minutes, while there is a network, and without a
/// foreground service. The system keeps it over restarts of the device.
final class WorkmanagerCheck implements PeriodicCheck {
  WorkmanagerCheck([Workmanager? workmanager])
    : _workmanager = workmanager ?? Workmanager();

  final Workmanager _workmanager;

  static const _name = 'notification-check';

  @override
  Future<void> schedule() async {
    // At every launch: an update of the app moves the entry point.
    await _workmanager.initialize(backgroundDispatcher);
    await _workmanager.registerPeriodicTask(
      _name,
      _name,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    );
  }

  @override
  Future<void> cancel() => _workmanager.cancelByUniqueName(_name);
}
