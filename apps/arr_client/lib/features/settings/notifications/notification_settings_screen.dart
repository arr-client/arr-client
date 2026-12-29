library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';
import '../../../app/screens/read_failed.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import 'choice_switch.dart';
import 'delivery_explanation.dart';
import 'instance_subscriptions.dart';
import 'notification_permission_tile.dart';
import 'notification_providers.dart';

class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  static const _plain = [
    NotificationEventType.imported,
    NotificationEventType.ownRequestUpdate,
    NotificationEventType.pendingRequest,
  ];

  static const _trouble = [
    NotificationEventType.downloadProblem,
    NotificationEventType.healthIssue,
    NotificationEventType.failedRequest,
  ];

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
            when profile.profile.id == scope.profileId =>
          _body(context, ref, scope, profile, enabled),
        (_, AsyncError(isLoading: false), _) ||
        (_, _, AsyncError(isLoading: false)) => ReadFailedMessage(
          onRetry: () {
            ref
              ..invalidate(profileInstancesProvider)
              ..invalidate(notificationSubscriptionsProvider);
          },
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
        final padding = EdgeInsets.symmetric(horizontal: pageMargin(context));
        final note = padding.add(const EdgeInsets.symmetric(vertical: 16));
        final services = <Widget>[];
        final shownBy = <NotificationEventType, List<ActiveInstance>>{};
        for (final instance in scope.instances) {
          final id = instance.instance.id;
          final enabled = subscriptions[id] ?? const {};
          final shown = {...engine.offered(instance), ...enabled};
          if (shown.isEmpty) continue;
          for (final type in shown) {
            (shownBy[type] ??= []).add(instance);
          }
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
            if (services.isEmpty)
              Padding(
                padding: note,
                child: Text(strings.notificationsNoServices),
              )
            else ...[
              for (final type in _plain)
                if (shownBy[type] case final offering?)
                  ChoiceSwitch(
                    key: ValueKey(type),
                    type: type,
                    services: offering,
                    enabled: subscriptions,
                    padding: padding,
                  ),
              if (_trouble.any(shownBy.containsKey))
                ExpansionTile(
                  key: const ValueKey('trouble'),
                  tilePadding: padding,
                  childrenPadding: EdgeInsets.zero,
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  title: SectionHeading(
                    strings.choicesTroubleHeading,
                    maxLines: 8,
                  ),
                  children: [
                    Padding(
                      padding: padding.add(const EdgeInsets.only(bottom: 8)),
                      child: Text(strings.notifyServiceHealthAbout),
                    ),
                    for (final type in _trouble)
                      if (shownBy[type] case final offering?)
                        ChoiceSwitch(
                          key: ValueKey(type),
                          type: type,
                          services: offering,
                          enabled: subscriptions,
                          padding: padding,
                        ),
                  ],
                ),
              ExpansionTile(
                key: const ValueKey('byService'),
                tilePadding: padding,
                childrenPadding: EdgeInsets.zero,
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                title: SectionHeading(strings.choicesMore, maxLines: 8),
                children: services,
              ),
            ],
            if (profile.instances.any((instance) => !instance.enabled))
              Padding(
                padding: note,
                child: Text(strings.notificationsDisabledServices),
              ),
            const Divider(),
            DeliveryExplanation(
              profileName: profile.profile.name,
              padding: padding,
            ),
          ],
        );
      },
    );
  }
}
