library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../home/dashboard/request_board_data.dart';

int? waitingApprovals(WidgetRef ref, String instanceId) {
  final approves =
      ref
          .watch(scopeProvider)
          ?.instance(instanceId)
          ?.permissions
          .contains(ServicePermission.manageRequests) ??
      false;
  if (!approves) return null;
  final board = ref
      .watch(requestBoardProvider(instanceId))
      ?.firstOrNull
      ?.value
      ?.firstOrNull;
  final pending = board?.counts.pending ?? 0;
  return pending > 0 ? pending : null;
}

Future<void> reloadWaiting(WidgetRef ref, String instanceId) => ref
    .read(requestBoardProvider(instanceId).notifier)
    .reload(instanceId: instanceId);

class WaitingApprovalLine extends ConsumerWidget {
  const WaitingApprovalLine({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = waitingApprovals(ref, instanceId);
    if (pending == null) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    final provider = ref
        .watch(scopeProvider)
        ?.instance(instanceId)
        ?.capability(CapabilityKind.request);
    final board = ref
        .watch(requestBoardProvider(instanceId))
        ?.firstOrNull
        ?.value
        ?.firstOrNull;
    final text = strings.requestBoardNeedsApproval(pending);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        PosterRail.margin,
        8,
        PosterRail.margin,
        0,
      ),
      child: Semantics(
        container: true,
        button: provider != null,
        label: text,
        excludeSemantics: true,
        onTap: provider == null
            ? null
            : () => _open(context, ref, provider, board),
        child: InkWell(
          onTap: provider == null
              ? null
              : () => _open(context, ref, provider, board),
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Icon(
                  Icons.hourglass_top,
                  size: 20,
                  color: CinemaColors.of(context).textMuted,
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(text, style: CinemaText.reason(context))),
                Icon(
                  Icons.chevron_right,
                  color: CinemaColors.of(context).textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _open(
    BuildContext context,
    WidgetRef ref,
    RequestProvider provider,
    RequestBoard? board,
  ) {
    final pending = board?.counts.pending;
    unawaited(() async {
      await context.push<void>(
        provider
            .requestsRoute(
              state: RequestStateFilter.pending,
              scope: board?.scope,
              counted: pending,
            )
            .location,
      );
      if (!context.mounted) return;
      await reloadWaiting(ref, instanceId);
    }());
  }
}
