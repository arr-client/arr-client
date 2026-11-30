import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../composition.dart';
import 'device_notifications.dart';
import 'notice_wording.dart';

/// One background check: what is new in the active profile's instances since
/// the last one is shown as notifications. [start] makes services for an
/// isolate without a screen, which are closed again.
///
/// While the app may not show notifications, nothing is opened or read, so that
/// what happens meanwhile is still new once it may.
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

/// Does not throw: one that fails must not keep the others from being shown,
/// as the engine will not report them again.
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
    // The type only: the text of an error may quote an address or a secret.
    log.log(
      LogLevel.warning,
      'A notification could not be shown (${error.runtimeType})',
    );
  }
}
