library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/background/notification_service.dart';
import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import 'notification_providers.dart';

final _inFlight = <String>{};

Future<void> changeSubscriptions(
  BuildContext context,
  WidgetRef ref, {
  required NotificationEventType type,
  required List<ActiveInstance> instances,
  required bool on,
}) async {
  final key =
      '$on ${type.name} ${[for (final i in instances) i.instance.id].join(',')}';
  if (!_inFlight.add(key)) return;
  try {
    await _change(context, ref, type: type, instances: instances, on: on);
  } finally {
    _inFlight.remove(key);
  }
}

Future<void> _change(
  BuildContext context,
  WidgetRef ref, {
  required NotificationEventType type,
  required List<ActiveInstance> instances,
  required bool on,
}) async {
  final failed = AppLocalizations.of(context).changeFailed;
  final services = ref.read(appServicesProvider);
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final engine = services.notifications.engine;
  final added = <ActiveInstance>[];
  Object? problem;

  Future<void> change(ActiveInstance instance) async {
    try {
      if (on) {
        await engine.subscribe(instance, type);
        added.add(instance);
      } else {
        await engine.unsubscribe(instance.instance.id, type);
      }
    } catch (error) {
      problem ??= error;
    }
  }

  await Future.wait([
    for (final instance in instances) change(instance),
    if (on) _askPermission(services.notifications, services.log, container),
  ]);
  final error = problem;
  if (error == null) return;
  for (final instance in added) {
    try {
      await engine.unsubscribe(instance.instance.id, type);
    } catch (_) {
      continue;
    }
  }
  services.log.log(
    LogLevel.warning,
    'A notification setting could not be saved (${error.runtimeType})',
  );
  if (messenger.mounted) {
    messenger.showSnackBar(SnackBar(content: Text(failed)));
  }
}

Future<void> _askPermission(
  NotificationService notifications,
  Logger log,
  ProviderContainer container,
) async {
  try {
    await notifications.requestPermission();
  } catch (error) {
    log.log(
      LogLevel.warning,
      'The permission could not be asked for (${error.runtimeType})',
    );
  }
  container.invalidate(notificationsAllowedProvider);
}
