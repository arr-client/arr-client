library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../home_section.dart';
import 'movie_stats_block.dart';
import 'request_board_data.dart';
import 'request_rails.dart';

List<Widget> requestDashboard(String instanceId) => [
  SliverToBoxAdapter(child: RequestRails(instanceId: instanceId)),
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
        if (board != null)
          _Counts(
            board: board,
            approves: approves,
            onOpen: (route) => unawaited(_open(context, ref, route)),
            routes: ref
                .watch(scopeProvider)
                ?.instance(instanceId)
                ?.capability(CapabilityKind.request),
          ),
      ],
    );
  }

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    ModuleRoute route,
  ) async {
    await context.push<void>(route.location);
    if (!context.mounted) return;
    await ref
        .read(requestBoardProvider(instanceId).notifier)
        .reload(instanceId: instanceId);
  }
}

class _Counts extends StatelessWidget {
  const _Counts({
    required this.board,
    required this.approves,
    required this.onOpen,
    required this.routes,
  });

  final RequestBoard board;

  final bool approves;

  final void Function(ModuleRoute route) onOpen;

  final RequestProvider? routes;

  VoidCallback? _list(RequestStateFilter state, int count) {
    final provider = routes;
    if (provider == null || count <= 0) return null;
    return () => onOpen(
      provider.requestsRoute(state: state, scope: board.scope, counted: count),
    );
  }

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
                onTap: _list(RequestStateFilter.pending, counts.pending),
                tapHint: strings.requestBoardOpensList,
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
              onTap: _list(RequestStateFilter.pending, counts.pending),
              tapHint: strings.requestBoardOpensList,
            ),
            CountTile(
              state: counts.processing > 0 ? ItemState.downloading : null,
              icon: Icons.downloading,
              label: strings.requestBoardProcessing,
              count: counts.processing,
              onTap: _list(RequestStateFilter.processing, counts.processing),
              tapHint: strings.requestBoardOpensList,
            ),
            CountTile(
              state: counts.available > 0 ? ItemState.downloaded : null,
              icon: Icons.check_circle_outline,
              label: strings.requestBoardAvailable,
              count: counts.available,
              onTap: _list(RequestStateFilter.available, counts.available),
              tapHint: strings.requestBoardOpensList,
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
              onTap: _list(RequestStateFilter.failed, counts.failed),
              tapHint: strings.requestBoardOpensList,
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
                onTap: routes == null || issues.open <= 0
                    ? null
                    : () => onOpen(routes!.issuesRoute(openOnly: true)),
                tapHint: strings.requestBoardOpensIssues,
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
  const _Line({
    required this.icon,
    required this.text,
    this.state,
    this.onTap,
    this.tapHint,
    super.key,
  });

  final IconData icon;
  final String text;
  final ItemState? state;
  final VoidCallback? onTap;
  final String? tapHint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = state?.tone(context);
    final background =
        tone?.container ?? theme.colorScheme.surfaceContainerHigh;
    final accent = tone?.accent ?? theme.colorScheme.onSurfaceVariant;
    final foreground = tone?.onContainer ?? theme.colorScheme.onSurface;
    final tap = onTap;
    final body = ConstrainedBox(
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
            if (tap != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.chevron_right,
                  size: MediaQuery.textScalerOf(context).scale(20),
                  color: accent,
                ),
              ),
          ],
        ),
      ),
    );
    return MergeSemantics(
      child: Semantics(
        button: tap != null,
        onTapHint: tapHint,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: tap == null
              ? body
              : Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: tap,
                    child: body,
                  ),
                ),
        ),
      ),
    );
  }
}
