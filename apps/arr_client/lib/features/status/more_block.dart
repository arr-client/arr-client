library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';

class MoreBlock extends ConsumerWidget {
  const MoreBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final reports = ref
        .watch(scopeProvider)
        ?.instance(instanceId)
        ?.capability(CapabilityKind.health);
    final tasks = reports is! SystemReports || reports.providesTasks;
    final updates = reports is! SystemReports || reports.providesUpdates;
    final margin =
        ListTileTheme.of(context).contentPadding ??
        const EdgeInsets.symmetric(horizontal: 16);
    Widget link(IconData icon, String label, String location) =>
        FilledButton.tonalIcon(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          icon: Icon(icon),
          label: Text(label),
          onPressed: () => unawaited(context.push<void>(location)),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: margin.add(const EdgeInsets.only(top: 16, bottom: 8)),
          child: Semantics(
            header: true,
            child: Text(
              strings.sysMoreHeading,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
        ),
        Padding(
          padding: margin,
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              if (tasks)
                link(
                  Icons.event_repeat,
                  strings.sysTasksTitle,
                  instanceTasksLocation(instanceId),
                ),
              if (updates)
                link(
                  Icons.system_update_alt,
                  strings.sysUpdatesTitle,
                  instanceUpdatesLocation(instanceId),
                ),
              link(
                Icons.list_alt,
                strings.sysEventsTitle,
                instanceEventsLocation(instanceId),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
