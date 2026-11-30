import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../composition.dart';
import 'background_check.dart';
import 'device_notifications.dart';

/// Where WorkManager's isolate starts. It has a Flutter engine of its own, with
/// the plugins registered, the local network permission among them.
@pragma('vm:entry-point')
void backgroundDispatcher() {
  Workmanager().executeTask(_runTask);
}

Future<bool> _runTask(String task, Map<String, dynamic>? input) async {
  try {
    await runBackgroundCheck(
      notifications: LocalNotifications(),
      start: _start,
    );
  } catch (error) {
    // No one reads the diagnostic log of this isolate. The type only.
    debugPrint('arr-client could not check (${error.runtimeType})');
  }
  // Also after a failure: the next one is due anyway.
  return true;
}

Future<AppServices> _start() => startOnDevice(inBackground: true);
