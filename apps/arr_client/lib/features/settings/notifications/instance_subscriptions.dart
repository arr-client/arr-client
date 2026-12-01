/// The switches of one service (spec story 12, scenario 1; FR-060).
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/background/notification_service.dart';
import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import 'notification_providers.dart';

/// The name of [instance] and a switch for each of [types]. Turning one on also
/// asks for the permission to show notifications.
class InstanceSubscriptions extends ConsumerWidget {
  const InstanceSubscriptions({
    required this.instance,
    required this.types,
    required this.enabled,
    required this.padding,
    super.key,
  });

  final ActiveInstance instance;

  /// In the order shown.
  final List<NotificationEventType> types;

  /// Those the user has turned on.
  final Set<NotificationEventType> enabled;

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: padding.add(const EdgeInsets.only(top: 16, bottom: 8)),
          child: Semantics(
            header: true,
            child: Text(
              instance.instance.name,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ),
        for (final type in types)
          SwitchListTile(
            contentPadding: padding,
            title: Text(switch (type) {
              NotificationEventType.imported => strings.notifyImported,
              NotificationEventType.downloadProblem =>
                strings.notifyDownloadProblem,
              NotificationEventType.healthIssue => strings.notifyHealth,
              NotificationEventType.pendingRequest =>
                strings.notifyPendingRequest,
              NotificationEventType.ownRequestUpdate =>
                strings.notifyOwnRequest,
            }),
            subtitle: type == NotificationEventType.healthIssue
                ? Text(strings.notifyHealthAbout)
                : null,
            value: enabled.contains(type),
            onChanged: (on) => unawaited(_set(context, ref, type, on)),
          ),
      ],
    );
  }

  Future<void> _set(
    BuildContext context,
    WidgetRef ref,
    NotificationEventType type,
    bool on,
  ) async {
    final failed = AppLocalizations.of(context).changeFailed;
    final services = ref.read(appServicesProvider);
    final messenger = ScaffoldMessenger.of(context);
    // Taken now: the row may be gone by the time the question is answered.
    final container = ProviderScope.containerOf(context, listen: false);
    final engine = services.notifications.engine;
    try {
      if (!on) {
        await engine.unsubscribe(instance.instance.id, type);
        return;
      }
      // Subscribing asks the server where to start from, which the question to
      // the user does not wait for.
      await Future.wait([
        engine.subscribe(instance, type),
        _askPermission(services.notifications, services.log, container),
      ]);
    } catch (error) {
      // The type only, as everywhere in the log.
      services.log.log(
        LogLevel.warning,
        'A notification setting could not be saved (${error.runtimeType})',
      );
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(failed)));
      }
    }
  }

  /// Does not throw: the subscription stands whatever the answer.
  Future<void> _askPermission(
    NotificationService notifications,
    Logger log,
    ProviderContainer container,
  ) async {
    try {
      await notifications.requestPermission();
    } catch (error) {
      // Such as while the question of another switch is still open.
      log.log(
        LogLevel.warning,
        'The permission could not be asked for (${error.runtimeType})',
      );
    }
    container.invalidate(notificationsAllowedProvider);
  }
}
