library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../home_section.dart';
import 'movie_stats_block.dart';
import 'request_board_data.dart';

List<Widget> requestDashboard(String instanceId) => [
  RequestBlock(instanceId: instanceId),
];

class RequestBlock extends ConsumerWidget {
  const RequestBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final provider = requestBoardProvider(instanceId);
    final answers = ref.watch(provider);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final board = answers.first.value?.firstOrNull;
    final approves =
        ref
            .watch(scopeProvider)
            ?.instance(instanceId)
            ?.permissions
            .contains(ServicePermission.manageRequests) ??
        false;
    return HomeSection(
      title: strings.requestBoardHeading,
      children: [
        ...homeServiceStates(
          context,
          answers,
          onRetry: (id) =>
              unawaited(ref.read(provider.notifier).reload(instanceId: id)),
        ),
        if (board != null) _Counts(board: board, approves: approves),
      ],
    );
  }
}

class _Counts extends StatelessWidget {
  const _Counts({required this.board, required this.approves});

  final RequestBoard board;

  final bool approves;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final counts = board.counts;
    final quota = board.quota;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (approves && counts.pending > 0)
          CountGrid(
            tiles: [
              _Line(
                key: const ValueKey('request-needs-approval'),
                state: ItemState.needsAttention,
                icon: Icons.warning_amber_outlined,
                text: strings.requestBoardNeedsApproval(counts.pending),
              ),
            ],
          ),
        HomeNote(
          board.scope == RequestScope.everyone
              ? strings.requestBoardEveryoneScope
              : strings.requestBoardOwnScope,
        ),
        if (counts.total == 0) HomeNote(strings.requestBoardEmpty),
        CountGrid(
          tiles: [
            CountTile(
              state: counts.pending > 0 ? ItemState.needsAttention : null,
              icon: Icons.schedule,
              label: strings.requestBoardWaiting,
              count: counts.pending,
            ),
            CountTile(
              state: counts.processing > 0 ? ItemState.downloading : null,
              icon: Icons.downloading,
              label: strings.requestBoardProcessing,
              count: counts.processing,
            ),
            CountTile(
              state: counts.available > 0 ? ItemState.downloaded : null,
              icon: Icons.check_circle_outline,
              label: strings.requestBoardAvailable,
              count: counts.available,
            ),
            CountTile(
              state: counts.declined > 0 ? ItemState.missing : null,
              icon: Icons.block,
              label: strings.requestBoardDeclined,
              count: counts.declined,
            ),
            CountTile(
              state: counts.failed > 0 ? ItemState.missing : null,
              icon: Icons.error_outline,
              label: strings.requestBoardFailed,
              count: counts.failed,
            ),
          ],
        ),
        if (board.issues case final issues?)
          CountGrid(
            tiles: [
              _Line(
                key: const ValueKey('request-open-issues'),
                state: issues.open > 0 ? ItemState.needsAttention : null,
                icon: Icons.error_outline,
                text: issues.scope == RequestScope.everyone
                    ? strings.requestBoardOpenIssues(issues.open)
                    : strings.requestBoardOwnOpenIssues(issues.open),
              ),
            ],
          ),
        if (quota?.movies != null || quota?.series != null)
          CountGrid(
            tiles: [
              if (quota?.movies case final usage?)
                _Line(
                  key: const ValueKey('request-quota-movies'),
                  icon: Icons.movie_outlined,
                  text: strings.requestBoardQuotaMovies(_usage(strings, usage)),
                ),
              if (quota?.series case final usage?)
                _Line(
                  key: const ValueKey('request-quota-series'),
                  icon: Icons.tv_outlined,
                  text: strings.requestBoardQuotaSeries(_usage(strings, usage)),
                ),
            ],
          ),
      ],
    );
  }

  static String _usage(AppLocalizations strings, QuotaUsage usage) {
    final limit = usage.limit;
    if (limit == null) return strings.requestBoardQuotaUnlimited;
    final days = usage.days;
    return days == null
        ? strings.requestBoardQuotaUsed(usage.used, limit)
        : strings.requestBoardQuotaUsedInDays(usage.used, limit, days);
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text, this.state, super.key});

  final IconData icon;
  final String text;
  final ItemState? state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = state?.tone(context);
    final background =
        tone?.container ?? theme.colorScheme.surfaceContainerHigh;
    final accent = tone?.accent ?? theme.colorScheme.onSurfaceVariant;
    final foreground = tone?.onContainer ?? theme.colorScheme.onSurface;
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    icon,
                    size: MediaQuery.textScalerOf(context).scale(20),
                    color: accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(text, style: TextStyle(color: foreground)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
