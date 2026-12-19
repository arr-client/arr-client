import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../activity/queue/queue_controller.dart';
import '../activity/queue/queue_view_controller.dart';
import '../activity/queue/queue_watch.dart';
import '../calendar/calendar_data.dart';
import '../calendar/today.dart';
import 'attention_band.dart';
import 'dashboard/client_board_poll.dart';
import 'home_data.dart';
import 'home_freshness.dart';
import 'refresh_home.dart';
import 'requests_data.dart';
import 'service_mark.dart';
import 'service_tiles_data.dart';

const _minTileWidth = 156.0;
const _gap = 12.0;

Future<void> refreshServiceTiles(WidgetRef ref) {
  final today = ref.read(todayProvider);
  return Future.wait([
    ref.read(queueProvider.notifier).refresh(),
    ref.read(calendarEventsProvider(upcomingRange(today)).notifier).reload(),
    ref.read(importedOnProvider(today).notifier).reload(),
    ref.read(healthProvider.notifier).reload(),
    ref.read(homeRequestsProvider(HomeRequests.pending).notifier).reload(),
    reloadBoardCounts(ref),
  ]);
}

class ServiceTiles extends ConsumerWidget {
  const ServiceTiles({required this.instances, super.key});

  final List<Instance> instances;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final tiles = serviceTiles(ref, instances);
    return HomeFreshness(
      child: QueueWatch(
        child: ClientBoardsPoll(
          child: Builder(
            builder: (pollContext) => RefreshIndicator(
              onRefresh: () async {
                await refreshServiceTiles(ref);
                if (pollContext.mounted) VisiblePoller.restart(pollContext);
              },
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final margin = screenMargin(constraints.maxWidth);
                  final available = constraints.maxWidth - 2 * margin;
                  final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
                  final columns = scale >= 1.5
                      ? 1
                      : (((available + _gap) / (_minTileWidth * scale + _gap))
                                .floor())
                            .clamp(1, 4);
                  final width = (available - _gap * (columns - 1)) / columns;
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(margin, 8, margin, 24),
                    children: [
                      AttentionBand(instances: instances),
                      if (tiles.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(strings.allServicesDisabled),
                        )
                      else
                        Wrap(
                          spacing: _gap,
                          runSpacing: _gap,
                          children: [
                            for (final tile in tiles)
                              SizedBox(
                                key: ValueKey(tile.instance.id),
                                width: width,
                                child: ServiceTile(
                                  info: tile,
                                  onAttention: () {
                                    ref
                                        .read(queueViewProvider.notifier)
                                        .filter(
                                          const QueueFilter(
                                            statuses: {
                                              QueueStatusFilter.warning,
                                            },
                                          ),
                                        );
                                    context.go(activityLocation('queue'));
                                  },
                                  onTap: () => context.go(
                                    tile.module == null
                                        ? editInstanceLocation(tile.instance.id)
                                        : serviceLocation(tile.instance.id),
                                  ),
                                ),
                              ),
                          ],
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ServiceTile extends StatelessWidget {
  const ServiceTile({
    required this.info,
    required this.onTap,
    this.onAttention,
    super.key,
  });

  final ServiceTileInfo info;
  final VoidCallback onTap;
  final VoidCallback? onAttention;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = ServiceStatusColors.of(context);
    final status = info.status;
    final (tone, statusIcon, statusText) = switch (status) {
      TileStatus.connected => (
        palette.connected,
        Icons.check_circle_outline,
        strings.tileStatusConnected,
      ),
      TileStatus.warning => (
        palette.warning,
        Icons.warning_amber_outlined,
        strings.tileStatusWarning,
      ),
      TileStatus.problem => (
        palette.problem,
        Icons.error_outline,
        strings.tileStatusProblem,
      ),
      TileStatus.unauthorised => (
        palette.unauthorised,
        Icons.lock_outline,
        strings.tileStatusUnauthorised,
      ),
      TileStatus.checking => (
        palette.neutral,
        Icons.sync,
        strings.tileStatusChecking,
      ),
      TileStatus.notChecked => (
        palette.neutral,
        Icons.help_outline,
        strings.tileStatusNotChecked,
      ),
      TileStatus.unsupported => (
        palette.neutral,
        Icons.block,
        strings.tileStatusUnsupported,
      ),
    };
    final statusColor = tone.accent;
    final background = tone.container;
    final onTile = tone.onContainer;
    final serviceName =
        info.module?.descriptor.displayName ?? info.instance.serviceType;

    String counterText(TileCounter counter) {
      final count = counter.count;
      if (count == null) {
        return strings.tileCounterLoading(
          counter.kind.name.replaceFirst('pendingRequests', 'pending'),
        );
      }
      return switch (counter.kind) {
        TileCounterKind.downloading => strings.tileDownloading(count),
        TileCounterKind.queueWaiting => strings.tileQueueWaiting(count),
        TileCounterKind.queueAttentionWarning =>
          strings.tileQueueAttentionWarning(count),
        TileCounterKind.queueAttentionError => strings.tileQueueAttentionError(
          count,
        ),
        TileCounterKind.queueSeen => strings.tileQueueSeen(count),
        TileCounterKind.newToday => strings.tileNewToday(count),
        TileCounterKind.upcoming => strings.tileUpcoming(count),
        TileCounterKind.pendingRequests => strings.tilePendingRequests(count),
        TileCounterKind.problems => strings.tileProblems(count),
        TileCounterKind.indexersOn => strings.tileIndexersOn(count),
        TileCounterKind.indexersPaused => strings.tileIndexersPaused(count),
        TileCounterKind.indexersOff => strings.tileIndexersOff(count),
        TileCounterKind.queries => strings.tileQueries(count),
        TileCounterKind.grabs => strings.tileGrabs(count),
        TileCounterKind.wantedMovies => strings.tileWantedMovies(count),
        TileCounterKind.wantedEpisodes => strings.tileWantedEpisodes(count),
        TileCounterKind.providersThrottled => strings.tileProvidersThrottled(
          count,
        ),
        TileCounterKind.providersFailing => strings.tileProvidersFailing(count),
        TileCounterKind.missing => strings.tileMissing(count),
        TileCounterKind.requestsProcessing => strings.tileRequestsProcessing(
          count,
        ),
        TileCounterKind.requestsAvailable => strings.tileRequestsAvailable(
          count,
        ),
        TileCounterKind.requestsDeclined => strings.tileRequestsDeclined(count),
        TileCounterKind.requestsFailed => strings.tileRequestsFailed(count),
        TileCounterKind.openIssues => strings.tileOpenIssues(count),
        TileCounterKind.ownOpenIssues => strings.tileOwnOpenIssues(count),
        TileCounterKind.torrentsCompleted => strings.tileTorrentsCompleted(
          count,
        ),
        TileCounterKind.torrentsStalled => strings.tileTorrentsStalled(count),
        TileCounterKind.torrentsPaused => strings.tileTorrentsPaused(count),
        TileCounterKind.torrentsErrored => strings.tileTorrentsErrored(count),
        TileCounterKind.downSpeed => strings.tileDownSpeed(
          formatSpeed(context, count),
        ),
        TileCounterKind.upSpeed => strings.tileUpSpeed(
          formatSpeed(context, count),
        ),
      };
    }

    final states = ItemStateColors.ofContext(context);

    (StateTone, IconData)? pillOf(
      TileCounter counter,
    ) => switch (counter.kind) {
      TileCounterKind.torrentsCompleted => (
        states.downloaded,
        Icons.check_circle_outline,
      ),
      TileCounterKind.torrentsStalled => (
        states.needsAttention,
        Icons.hourglass_empty,
      ),
      TileCounterKind.torrentsPaused => (
        states.needsAttention,
        Icons.pause_circle_outline,
      ),
      TileCounterKind.torrentsErrored => (states.missing, Icons.error_outline),
      TileCounterKind.pendingRequests => (
        states.needsAttention,
        Icons.schedule,
      ),
      TileCounterKind.requestsProcessing => (
        states.downloading,
        Icons.downloading,
      ),
      TileCounterKind.requestsAvailable => (
        states.downloaded,
        Icons.check_circle_outline,
      ),
      TileCounterKind.requestsDeclined => (states.missing, Icons.block),
      TileCounterKind.requestsFailed => (states.missing, Icons.error_outline),
      TileCounterKind.openIssues || TileCounterKind.ownOpenIssues => (
        states.needsAttention,
        Icons.error_outline,
      ),
      TileCounterKind.downSpeed => (states.downloading, Icons.arrow_downward),
      TileCounterKind.upSpeed => (states.downloaded, Icons.arrow_upward),
      TileCounterKind.downloading => (states.downloading, Icons.downloading),
      TileCounterKind.queueAttentionError => (
        states.missing,
        Icons.error_outline,
      ),
      TileCounterKind.queueAttentionWarning => (
        states.needsAttention,
        Icons.warning_amber_outlined,
      ),
      TileCounterKind.queueWaiting => (palette.neutral, Icons.schedule),
      TileCounterKind.indexersOn => (
        palette.connected,
        Icons.check_circle_outline,
      ),
      TileCounterKind.indexersPaused => (
        palette.warning,
        Icons.pause_circle_outline,
      ),
      TileCounterKind.indexersOff => (
        palette.neutral,
        Icons.power_settings_new,
      ),
      TileCounterKind.wantedMovies || TileCounterKind.wantedEpisodes =>
        (counter.count ?? 0) > 0
            ? (palette.warning, Icons.subtitles_off_outlined)
            : (palette.connected, Icons.check_circle_outline),
      TileCounterKind.providersThrottled => (
        states.needsAttention,
        Icons.pause_circle_outline,
      ),
      TileCounterKind.providersFailing => (states.missing, Icons.error_outline),
      TileCounterKind.missing => (states.missing, ItemState.missing.stateIcon),
      _ => null,
    };

    bool isAttention(TileCounter counter) =>
        counter.kind == TileCounterKind.queueAttentionError ||
        counter.kind == TileCounterKind.queueAttentionWarning;

    Widget tappable(TileCounter counter, Widget child) =>
        isAttention(counter) && onAttention != null
        ? InkWell(
            onTap: onAttention,
            borderRadius: BorderRadius.circular(8),
            child: child,
          )
        : child;

    final label = [
      strings.tileLabel(serviceName, info.instance.name, statusText),
      for (final counter in info.counters)
        if (counter.count != null) counterText(counter),
    ].join(', ');

    return Semantics(
      button: true,
      label: label,
      hint: strings.tileHint(info.instance.name),
      onTap: onTap,
      customSemanticsActions: {
        if (onAttention != null &&
            info.counters.any(
              (counter) =>
                  counter.kind == TileCounterKind.queueAttentionError ||
                  counter.kind == TileCounterKind.queueAttentionWarning,
            ))
          CustomSemanticsAction(label: strings.tileAttentionOpens):
              onAttention!,
      },
      excludeSemantics: true,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: statusColor, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 120),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ServiceMark(
                        descriptor: info.module?.descriptor,
                        size: 44,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              serviceName,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: onTile,
                              ),
                            ),
                            Text(
                              info.instance.name,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: onTile,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(statusIcon, size: 18, color: statusColor),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          statusText,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: onTile,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (info.counters.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    for (final counter in info.counters)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: tappable(counter, switch (pillOf(counter)) {
                          (final pillTone, final pillIcon) => DecoratedBox(
                            decoration: BoxDecoration(
                              color: pillTone.container,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight:
                                    counter.kind == TileCounterKind.missing ||
                                        isAttention(counter)
                                    ? 48
                                    : 0,
                              ),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                widthFactor: 1,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        pillIcon,
                                        size: 16,
                                        color: pillTone.accent,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          counterText(counter),
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                                color: pillTone.onContainer,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          _ => Text(
                            counterText(counter),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: onTile,
                            ),
                          ),
                        }),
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
