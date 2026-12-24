library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/destinations.dart';
import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'quiet_service_lines.dart';
import 'service_mark.dart';
import 'service_tiles_data.dart';

enum StripStatus { ready, signedOut, unreachable, unread, unsupported }

class ServicesStrip extends ConsumerWidget {
  const ServicesStrip({required this.instances, super.key});

  final List<Instance> instances;

  static const itemWidth = 96.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final scope = ref.watch(scopeProvider);
    final modules = ref.watch(appServicesProvider).modules;
    final enabled = [
      for (final instance in instances)
        if (instance.enabled) instance,
    ];
    final failures = homeReadFailures(ref, enabled);
    final feedFailures = homeReadFailures(ref, enabled, boards: false);
    final items = [
      for (final instance in enabled)
        _StripItem(
          key: ValueKey(('service', instance.id)),
          instance: instance,
          module: modules[instance.serviceType],
          status: modules[instance.serviceType] == null
              ? StripStatus.unsupported
              : switch (serviceReach(
                  scope?.instance(instance.id),
                  instance,
                  failure: failures[instance.id],
                )) {
                  ServiceReach.signedOut => StripStatus.signedOut,
                  ServiceReach.unreachable => StripStatus.unreachable,
                  ServiceReach.reachable =>
                    feedFailures[instance.id] == null
                        ? StripStatus.ready
                        : StripStatus.unread,
                },
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: PosterRail.margin,
          ),
          child: Semantics(
            header: true,
            child: Text(
              strings.homeServicesHeading,
              style: CinemaText.railHeading(context),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: PosterRail.margin,
              vertical: 8,
            ),
            child: Text(
              strings.allServicesDisabled,
              style: CinemaText.reason(context),
            ),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: PosterRail.margin,
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: items,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: PosterRail.margin - 8,
          ),
          child: Wrap(
            children: [
              TextButton(
                onPressed: () => context.go(moreLocation(MoreEntry.services)),
                child: Text(strings.manageServices),
              ),
              TextButton(
                onPressed: () => context.push(serviceHealthLocation),
                child: Text(strings.serviceHealthTitle),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StripItem extends StatelessWidget {
  const _StripItem({
    required this.instance,
    required this.module,
    required this.status,
    super.key,
  });

  final Instance instance;
  final ServiceModule? module;
  final StripStatus status;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final word = switch (status) {
      StripStatus.ready => null,
      StripStatus.signedOut => strings.tileSignInAgain,
      StripStatus.unreachable => strings.tileNotReachable,
      StripStatus.unread => strings.homeStripUnread,
      StripStatus.unsupported => strings.tileStatusUnsupported,
    };
    final serviceName = module?.descriptor.displayName ?? instance.serviceType;
    final label = word == null
        ? strings.tileLabelPlain(serviceName, instance.name)
        : strings.tileLabel(serviceName, instance.name, word);
    final location = module == null || status == StripStatus.signedOut
        ? editInstanceLocation(instance.id)
        : serviceLocation(instance.id);
    void open() => context.go(location);
    final cinema = CinemaColors.of(context);
    return SizedBox(
      width: ServicesStrip.itemWidth,
      child: Semantics(
        button: true,
        container: true,
        excludeSemantics: true,
        label: label,
        hint: strings.tileHint(instance.name),
        onTap: open,
        child: InkWell(
          onTap: open,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ServiceMark(descriptor: module?.descriptor, size: 40),
                  const SizedBox(height: 8),
                  Text(
                    instance.name,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: CinemaText.cardTitle(context),
                  ),
                  if (word != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: SizedBox.square(
                            dimension: ReadStamp.dotSize,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: cinema.textDim,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(word, style: CinemaText.stamp(context)),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
