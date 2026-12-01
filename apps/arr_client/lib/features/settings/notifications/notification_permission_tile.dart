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
/// system's settings.
class NotificationPermissionTile extends ConsumerWidget {
  const NotificationPermissionTile({required this.padding, super.key});

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    return switch (ref.watch(notificationsAllowedProvider)) {
      AsyncValue(value: true) => ListTile(
        contentPadding: padding,
        leading: const Icon(Icons.notifications_active_outlined),
        title: Text(strings.notificationsAllowed),
      ),
      AsyncValue(value: false) => _notShown(
        context,
        ref,
        title: strings.notificationsNotAllowed,
        explanation: strings.notificationsNotAllowedAbout,
      ),
      AsyncError() => _notShown(
        context,
        ref,
        title: strings.notificationsStateUnknown,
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
        child: OutlinedButton(
          onPressed: () => unawaited(_openSettings(context, ref)),
          child: Text(AppLocalizations.of(context).notificationsOpenSettings),
        ),
      ),
    ],
  );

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
