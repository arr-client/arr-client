/// The permission state of the notification settings (spec story 12,
/// scenario 4).
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import 'notification_providers.dart';

/// Says whether notifications are allowed and, unless they are, offers the
/// system's settings. While some are turned on, as an import can bring them, it
/// also offers to ask for the permission.
class NotificationPermissionTile extends ConsumerWidget {
  const NotificationPermissionTile({
    required this.switches,
    required this.subscribed,
    required this.padding,
    super.key,
  });

  /// Whether the screen lists any switch.
  final bool switches;

  /// Whether any notification of the active profile is turned on.
  final bool subscribed;

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    return switch (ref.watch(notificationsAllowedProvider)) {
      // First, as the value read before is still there after a failed read.
      AsyncValue(hasError: true) => _notShown(
        context,
        ref,
        title: strings.notificationsStateUnknown,
      ),
      AsyncValue(value: true) => ListTile(
        contentPadding: padding,
        leading: const Icon(Icons.notifications_active_outlined),
        title: Text(strings.notificationsAllowed),
      ),
      AsyncValue(value: false) => _notShown(
        context,
        ref,
        title: strings.notificationsNotAllowed,
        explanation: subscribed
            ? strings.notificationsBlockedAbout
            : switches
            ? strings.notificationsNotAllowedAbout
            : strings.notificationsCannotShow,
        // Until one is turned on there is nothing to ask for.
        canAsk: subscribed,
      ),
      // Nothing is claimed before it is known.
      _ => const SizedBox.shrink(),
    };
  }

  Widget _notShown(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    String? explanation,
    bool canAsk = false,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ListTile(
        contentPadding: padding,
        leading: const Icon(Icons.notifications_off_outlined),
        title: Text(title),
        subtitle: explanation == null ? null : Text(explanation),
      ),
      Padding(
        padding: padding.add(const EdgeInsets.only(bottom: 8)),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (canAsk)
              FilledButton(
                onPressed: () => unawaited(_allow(context, ref)),
                child: Text(AppLocalizations.of(context).notificationsAllow),
              ),
            OutlinedButton(
              onPressed: () => unawaited(_openSettings(context, ref)),
              child: Text(
                AppLocalizations.of(context).notificationsOpenSettings,
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Future<void> _allow(BuildContext context, WidgetRef ref) async {
    final refused = AppLocalizations.of(context).notificationsStillNotAllowed;
    final services = ref.read(appServicesProvider);
    final messenger = ScaffoldMessenger.of(context);
    // Taken now: the screen may be gone by the time the question is answered.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final allowed = await services.notifications.requestPermission();
      // The system may no longer show the question, so say what happened.
      if (!allowed && messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(refused)));
      }
    } catch (error) {
      services.log.log(
        LogLevel.warning,
        'The permission could not be asked for (${error.runtimeType})',
      );
    }
    container.invalidate(notificationsAllowedProvider);
  }

  Future<void> _openSettings(BuildContext context, WidgetRef ref) async {
    final failed = AppLocalizations.of(context).notificationsSettingsFailed;
    final services = ref.read(appServicesProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await services.notifications.openSettings();
    } catch (error) {
      // The type only, as everywhere in the log.
      services.log.log(
        LogLevel.warning,
        'The system settings could not be opened (${error.runtimeType})',
      );
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(failed)));
      }
    }
  }
}
