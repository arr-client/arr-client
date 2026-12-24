import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/navigation/destinations.dart';
import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../settings/instances/status.dart';
import 'home_section.dart';
import 'quiet_service_lines.dart';
import 'service_tiles_data.dart';

class ServicesSection extends ConsumerWidget {
  const ServicesSection({required this.instances, super.key});

  final List<Instance> instances;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final modules = ref.watch(appServicesProvider).modules;
    final scope = ref.watch(scopeProvider);
    final enabled = [
      for (final instance in instances)
        if (instance.enabled) instance,
    ];
    final failures = homeReadFailures(ref, enabled);
    return HomeSection(
      title: strings.moreServices,
      children: [
        if (enabled.isEmpty) ListTile(title: Text(strings.allServicesDisabled)),
        for (final instance in enabled)
          _tile(
            context,
            instance,
            modules[instance.serviceType],
            serviceReach(
              scope?.instance(instance.id),
              instance,
              failure: failures[instance.id],
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: TextButton(
              onPressed: () => context.go(moreLocation(MoreEntry.services)),
              child: Text(strings.manageServices),
            ),
          ),
        ),
      ],
    );
  }

  Widget _tile(
    BuildContext context,
    Instance instance,
    ServiceModule? module,
    ServiceReach reach,
  ) => ListTile(
    key: ValueKey(instance.id),
    leading: Icon(module?.descriptor.icon ?? Icons.help_outline),
    title: Text(instance.name),
    subtitle: module == null
        ? Text(AppLocalizations.of(context).serviceUnsupported)
        : switch (reach) {
            ServiceReach.reachable => InstanceStatus(
              instance: instance,
              module: module,
            ),
            ServiceReach.signedOut => Text(
              AppLocalizations.of(context).tileSignInAgain,
            ),
            ServiceReach.unreachable => Text(
              AppLocalizations.of(context).tileNotReachable,
            ),
          },
    onTap: module == null
        ? null
        : () => unawaited(context.push(editInstanceLocation(instance.id))),
  );
}
