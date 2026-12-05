import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../composition.dart';
import 'device_notifications.dart';
import 'notice_wording.dart';

Future<void> runBackgroundCheck({
  required DeviceNotifications notifications,
  required Future<AppServices> Function() start,
  List<Locale>? locales,
}) async {
  await notifications.initialize();
  if (!await notifications.allowed()) return;
  final services = await start();
  try {
    final scope = services.registry.scope;
    if (scope == null) return;
    final strings = notificationStrings(
      locales ?? WidgetsBinding.instance.platformDispatcher.locales,
    );
    await notifications.createChannels(channelTexts(strings));
    final notices = await services.notifications.engine.check(scope);
    await Future.wait([
      for (final notice in notices)
        _show(notice, scope, strings, notifications, services.log),
    ]);
  } finally {
    await services.close();
  }
}

Future<void> _show(
  Notice notice,
  ProfileScope scope,
  AppLocalizations strings,
  DeviceNotifications notifications,
  Logger log,
) async {
  try {
    final instance = scope.instance(notice.instanceId);
    if (instance == null) return;
    await notifications.show(await wordNotice(notice, instance, strings));
  } catch (error) {
    log.log(
      LogLevel.warning,
      'A notification could not be shown (${error.runtimeType})',
    );
  }
}
