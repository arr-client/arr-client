/// What to be notified of, and whether the system lets the app do it (spec
/// story 12; FR-060).
library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import 'delivery_explanation.dart';
import 'instance_subscriptions.dart';
import 'notification_permission_tile.dart';
import 'notification_providers.dart';

/// The permission, how delivery works and, for each service of the active
/// profile, a switch for each event it can report. All are off until turned on.
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final scope = ref.watch(scopeProvider);
    final saved = ref.watch(profileInstancesProvider);
    final subscriptions = ref.watch(notificationSubscriptionsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(strings.notificationSettings)),
      body: switch ((scope, saved, subscriptions)) {
        (
          final scope?,
          AsyncData(value: final profile?),
          AsyncData(value: final enabled),
        )
            // Not while one still shows the profile switched away from.
            when profile.profile.id == scope.profileId =>
          _body(context, ref, scope, profile, enabled),
        (_, AsyncError(), _) || (_, _, AsyncError()) => StateMessage(
          icon: Icons.error_outline,
          message: strings.loadFailed,
          announce: true,
        ),
        _ => Center(
          child: CircularProgressIndicator(
            semanticsLabel: UiLocalizations.of(context).loading,
          ),
        ),
      },
    );
  }

  Widget _body(
    BuildContext context,
    WidgetRef ref,
    ProfileScope scope,
    ProfileInstances profile,
    Map<String, Set<NotificationEventType>> subscriptions,
  ) {
    final strings = AppLocalizations.of(context);
    final engine = ref.watch(appServicesProvider).notifications.engine;
    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = EdgeInsets.symmetric(
          horizontal: screenMargin(constraints.maxWidth),
        );
        final note = padding.add(const EdgeInsets.symmetric(vertical: 16));
        final services = <Widget>[];
        for (final instance in scope.instances) {
          final id = instance.instance.id;
          final enabled = subscriptions[id] ?? const {};
          // What is on can be turned off, even if no longer offered.
          final shown = {...engine.offered(instance), ...enabled};
          if (shown.isEmpty) continue;
          services.add(
            InstanceSubscriptions(
              key: ValueKey(id),
              instance: instance,
              types: [
                for (final type in NotificationEventType.values)
                  if (shown.contains(type)) type,
              ],
              enabled: enabled,
              padding: padding,
            ),
          );
        }
        return ListView(
          children: [
            NotificationPermissionTile(
              switches: services.isNotEmpty,
              subscribed: scope.instances.any(
                (active) => subscriptions.containsKey(active.instance.id),
              ),
              padding: padding,
            ),
            DeliveryExplanation(
              profileName: profile.profile.name,
              padding: padding,
            ),
            const Divider(),
            if (services.isEmpty)
              Padding(
                padding: note,
                child: Text(strings.notificationsNoServices),
              ),
            ...services,
            if (profile.instances.any((instance) => !instance.enabled))
              Padding(
                padding: note,
                child: Text(strings.notificationsDisabledServices),
              ),
          ],
        );
      },
    );
  }
}
