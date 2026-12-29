library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import 'notification_changes.dart';

String choiceTitle(AppLocalizations strings, NotificationEventType type) =>
    switch (type) {
      NotificationEventType.imported => strings.choiceReadyToWatch,
      NotificationEventType.ownRequestUpdate => strings.choiceMyRequests,
      NotificationEventType.pendingRequest => strings.choiceWaitingForMe,
      NotificationEventType.downloadProblem => strings.choiceDownloads,
      NotificationEventType.healthIssue => strings.choiceProblems,
      NotificationEventType.failedRequest => strings.choiceUnsent,
    };

class ChoiceSwitch extends ConsumerWidget {
  const ChoiceSwitch({
    required this.type,
    required this.services,
    required this.enabled,
    required this.padding,
    super.key,
  });

  final NotificationEventType type;

  final List<ActiveInstance> services;

  final Map<String, Set<NotificationEventType>> enabled;

  final EdgeInsetsGeometry padding;

  bool _isOn(ActiveInstance service) =>
      enabled[service.instance.id]?.contains(type) ?? false;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final on = [
      for (final service in services)
        if (_isOn(service)) service,
    ];
    final off = [
      for (final service in services)
        if (!_isOn(service)) service,
    ];
    String names(List<ActiveInstance> list) =>
        [for (final service in list) service.instance.name].join(', ');
    return SwitchListTile(
      contentPadding: padding,
      title: Text(choiceTitle(strings, type)),
      subtitle: Text(
        on.isEmpty
            ? names(services)
            : off.isEmpty
            ? strings.choiceAllOn(names(services))
            : strings.choicePartly(names(on), names(off)),
      ),
      value: on.isNotEmpty,
      onChanged: (_) => unawaited(
        changeSubscriptions(
          context,
          ref,
          type: type,
          instances: off.isNotEmpty ? off : on,
          on: off.isNotEmpty,
        ),
      ),
    );
  }
}
