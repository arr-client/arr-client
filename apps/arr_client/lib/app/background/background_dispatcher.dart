import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../composition.dart';
import 'background_check.dart';
import 'device_notifications.dart';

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
    debugPrint('arr-client could not check (${error.runtimeType})');
  }
  return true;
}

Future<AppServices> _start() => startOnDevice(inBackground: true);
