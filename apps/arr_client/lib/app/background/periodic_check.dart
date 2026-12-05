import 'package:workmanager/workmanager.dart';

import 'background_dispatcher.dart';

abstract interface class PeriodicCheck {
  Future<void> schedule();

  Future<void> cancel();
}

final class NoPeriodicCheck implements PeriodicCheck {
  const NoPeriodicCheck();

  @override
  Future<void> schedule() async {}

  @override
  Future<void> cancel() async {}
}

final class WorkmanagerCheck implements PeriodicCheck {
  WorkmanagerCheck([Workmanager? workmanager])
    : _workmanager = workmanager ?? Workmanager();

  final Workmanager _workmanager;

  static const _name = 'notification-check';

  @override
  Future<void> schedule() async {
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
