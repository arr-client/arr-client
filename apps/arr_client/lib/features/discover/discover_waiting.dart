library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/service_answer.dart';
import '../home/dashboard/request_board_data.dart';

bool _approves(WidgetRef ref, String instanceId) =>
    ref
        .watch(scopeProvider)
        ?.instance(instanceId)
        ?.permissions
        .contains(ServicePermission.manageRequests) ??
    false;

ServiceAnswer<RequestBoard>? _answer(WidgetRef ref, String instanceId) =>
    ref.watch(requestBoardProvider(instanceId))?.firstOrNull;

int? waitingApprovals(WidgetRef ref, String instanceId) {
  if (!_approves(ref, instanceId)) return null;
  final pending =
      _answer(ref, instanceId)?.value?.firstOrNull?.counts.pending ?? 0;
  return pending > 0 ? pending : null;
}

typedef WaitingUnread = ({DateTime? readAt});

WaitingUnread? waitingUnread(WidgetRef ref, String instanceId) {
  if (!_approves(ref, instanceId)) return null;
  final answer = _answer(ref, instanceId);
  if (answer == null || answer.failure == null || answer.loading) return null;
  return (readAt: answer.value == null ? null : answer.fetchedAt);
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
    final unread = waitingUnread(ref, instanceId);
    if (pending == null && unread == null) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    final provider = ref
        .watch(scopeProvider)
        ?.instance(instanceId)
        ?.capability(CapabilityKind.request);
    final board = _answer(ref, instanceId)?.value?.firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        PosterRail.margin,
        8,
        PosterRail.margin,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (pending != null)
            _Row(
              text: strings.requestBoardNeedsApproval(pending),
              onTap: provider == null
                  ? null
                  : () => _open(context, ref, provider, board),
            ),
          if (unread != null) ...[
            _Row(text: strings.discoverWaitingUnread, live: true),
            if (unread.readAt case final at?) ReadStamp(readAt: at),
            TextButton(
              onPressed: () => unawaited(reloadWaiting(ref, instanceId)),
              child: Text(
                UiLocalizations.of(context).retry,
                semanticsLabel: strings.discoverWaitingRetry,
              ),
            ),
          ],
        ],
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

class _Row extends StatelessWidget {
  const _Row({required this.text, this.onTap, this.live = false});

  final String text;

  final bool live;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final muted = CinemaColors.of(context).textMuted;
    return Semantics(
      container: true,
      button: onTap != null,
      liveRegion: live,
      label: text,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Icon(
                onTap == null ? Icons.cloud_off_outlined : Icons.hourglass_top,
                size: 20,
                color: muted,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: CinemaText.reason(context))),
              if (onTap != null) Icon(Icons.chevron_right, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}
