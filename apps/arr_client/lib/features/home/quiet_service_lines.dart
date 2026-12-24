library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../onboarding/failure_text.dart';
import '../settings/profiles/switch_profile.dart';
import 'service_tiles_data.dart';

enum ServiceReach { reachable, signedOut, unreachable }

ServiceReach serviceReach(
  ActiveInstance? active,
  Instance instance, {
  ServiceFailure? failure,
}) {
  if (instance.authFailed) return ServiceReach.signedOut;
  return switch (active?.connection) {
    ConnectionOffline(failure: AuthFailed() || PermissionDenied()) =>
      ServiceReach.signedOut,
    ConnectionOffline(failure: UnsupportedVersion()) => ServiceReach.reachable,
    ConnectionOffline() => ServiceReach.unreachable,
    ConnectionOnline()
        when failure is AuthFailed || failure is PermissionDenied =>
      ServiceReach.signedOut,
    _ => ServiceReach.reachable,
  };
}

class QuietServiceLines extends ConsumerWidget {
  const QuietServiceLines({
    required this.instances,
    this.statuses = const {},
    super.key,
  });

  final List<Instance> instances;

  final Map<String, TileStatus> statuses;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(scopeProvider);
    final modules = ref.watch(appServicesProvider).modules;
    final failures = homeReadFailures(ref, instances);
    final lines = <Widget>[];
    var unreachable = 0;
    for (final instance in instances) {
      if (!instance.enabled) continue;
      final active = scope?.instance(instance.id);
      final name = instance.name;
      final reach = statuses[instance.id] == TileStatus.signedOut
          ? ServiceReach.signedOut
          : serviceReach(active, instance, failure: failures[instance.id]);
      switch (reach) {
        case ServiceReach.reachable:
          break;
        case ServiceReach.signedOut:
          lines.add(
            _SignedOutLine(
              key: ValueKey(('signedOut', instance.id)),
              name: name,
              id: instance.id,
            ),
          );
        case ServiceReach.unreachable:
          unreachable++;
          final failure = (active!.connection as ConnectionOffline).failure;
          final reason = testFailureText(
            context,
            failure,
            service:
                modules[instance.serviceType]?.descriptor.displayName ?? name,
            authKind: instance.authKind,
          ).title;
          lines.add(
            _NotReachableLine(
              key: ValueKey(('unreachable', instance.id)),
              name: name,
              id: instance.id,
              reason: reason,
              certificate:
                  failure is CertificateUntrusted ||
                  failure is CertificateChanged,
            ),
          );
      }
    }
    if (lines.isEmpty) return const SizedBox.shrink();
    final others = [
      for (final profile
          in ref.watch(profilesProvider).value?.all ?? const <Profile>[])
        if (profile.id != scope?.profileId) profile,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...lines,
          if (unreachable > 0 && others.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Wrap(
                spacing: 8,
                children: [
                  for (final profile in others)
                    TextButton(
                      onPressed: () =>
                          unawaited(switchProfile(context, ref, profile.id)),
                      child: Text(
                        AppLocalizations.of(context)
                            .switchProfile(profile.name),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SignedOutLine extends StatelessWidget {
  const _SignedOutLine({required this.name, required this.id, super.key});

  final String name;
  final String id;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final label = strings.homeSignInAgain(name);
    return Semantics(
      button: true,
      container: true,
      excludeSemantics: true,
      label: label,
      onTap: () => context.go(editInstanceLocation(id)),
      child: InkWell(
        onTap: () => context.go(editInstanceLocation(id)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.lock_outline, size: 20),
                const SizedBox(width: 12),
                Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotReachableLine extends StatelessWidget {
  const _NotReachableLine({
    required this.name,
    required this.id,
    required this.reason,
    required this.certificate,
    super.key,
  });

  final String name;
  final String id;
  final String reason;
  final bool certificate;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final what = strings.homeNotReachable(name);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          container: true,
          excludeSemantics: true,
          label: '$what. $reason',
          hint: strings.homeNotReachableOpens,
          onTap: () => context.go(serviceLocation(id)),
          child: InkWell(
            onTap: () => context.go(serviceLocation(id)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.cloud_off_outlined, size: 20, color: muted),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            what,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: muted,
                            ),
                          ),
                          Text(
                            reason,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (certificate)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () =>
                  unawaited(context.push(editInstanceLocation(id))),
              child: Text(
                strings.testReviewCertificate,
                semanticsLabel: '${strings.testReviewCertificate}, $name',
              ),
            ),
          ),
      ],
    );
  }
}
