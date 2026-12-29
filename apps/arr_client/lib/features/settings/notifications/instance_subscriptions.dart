library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import 'notification_changes.dart';

class InstanceSubscriptions extends ConsumerWidget {
  const InstanceSubscriptions({
    required this.instance,
    required this.types,
    required this.enabled,
    required this.padding,
    super.key,
  });

  final ActiveInstance instance;

  final List<NotificationEventType> types;

  final Set<NotificationEventType> enabled;

  final EdgeInsetsGeometry padding;

  static const _trouble = {
    NotificationEventType.downloadProblem,
    NotificationEventType.healthIssue,
    NotificationEventType.failedRequest,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final content = [
      for (final type in types)
        if (!_trouble.contains(type)) type,
    ];
    final trouble = [
      for (final type in types)
        if (_trouble.contains(type)) type,
    ];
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
        for (final type in content) _tile(context, ref, strings, type),
        if (trouble.isNotEmpty) ...[
          Padding(
            padding: padding.add(const EdgeInsets.only(top: 16)),
            child: Semantics(
              header: true,
              child: Text(
                strings.notifyServiceHealthHeading,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ),
          Padding(
            padding: padding,
            child: Text(strings.notifyServiceHealthAbout),
          ),
          for (final type in trouble) _tile(context, ref, strings, type),
        ],
      ],
    );
  }

  Widget _tile(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations strings,
    NotificationEventType type,
  ) => SwitchListTile(
    contentPadding: padding,
    title: Text(switch (type) {
      NotificationEventType.imported => strings.notifyImported,
      NotificationEventType.downloadProblem => strings.notifyDownloadProblem,
      NotificationEventType.healthIssue => strings.notifyHealth,
      NotificationEventType.pendingRequest => strings.notifyPendingRequest,
      NotificationEventType.ownRequestUpdate => strings.notifyOwnRequest,
      NotificationEventType.failedRequest => strings.notifyFailedRequest,
    }),
    subtitle: type == NotificationEventType.healthIssue
        ? Text(strings.notifyHealthAbout)
        : null,
    value: enabled.contains(type),
    onChanged: (on) => unawaited(
      changeSubscriptions(
        context,
        ref,
        type: type,
        instances: [instance],
        on: on,
      ),
    ),
  );
}
