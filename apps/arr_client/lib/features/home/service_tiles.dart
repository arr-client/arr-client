import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../activity/queue/queue_controller.dart';
import '../activity/queue/queue_watch.dart';
import '../calendar/calendar_data.dart';
import '../calendar/today.dart';
import 'dashboard/client_board_poll.dart';
import 'home_data.dart';
import 'home_freshness.dart';
import 'quiet_service_lines.dart';
import 'refresh_home.dart';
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
                      QuietServiceLines(
                        instances: instances,
                        statuses: {
                          for (final tile in tiles)
                            tile.instance.id: tile.status,
                        },
                      ),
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
  const ServiceTile({required this.info, required this.onTap, super.key});

  final ServiceTileInfo info;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (statusIcon, statusText) = switch (info.status) {
      TileStatus.ready => (null, null),
      TileStatus.signedOut => (Icons.lock_outline, strings.tileSignInAgain),
      TileStatus.unreachable => (
        Icons.cloud_off_outlined,
        strings.tileNotReachable,
      ),
      TileStatus.checking => (Icons.sync, strings.tileStatusChecking),
      TileStatus.notChecked => (
        Icons.help_outline,
        strings.tileStatusNotChecked,
      ),
      TileStatus.unsupported => (Icons.block, strings.tileStatusUnsupported),
    };
    final statusColor = info.status == TileStatus.signedOut
        ? colors.onSurface
        : colors.onSurfaceVariant;
    final serviceName =
        info.module?.descriptor.displayName ?? info.instance.serviceType;

    String counterText(TileCounter counter) {
      final count = counter.count;
      if (count == null) {
        return strings.tileCounterLoading(counter.kind.name);
      }
      return switch (counter.kind) {
        TileCounterKind.downloading => strings.tileDownloading(count),
        TileCounterKind.newToday => strings.tileNewToday(count),
        TileCounterKind.upcoming => strings.tileUpcoming(count),
        TileCounterKind.indexersOn => strings.tileIndexersOn(count),
        TileCounterKind.indexersOff => strings.tileIndexersOff(count),
        TileCounterKind.queries => strings.tileQueries(count),
        TileCounterKind.grabs => strings.tileGrabs(count),
        TileCounterKind.requestsProcessing => strings.tileRequestsProcessing(
          count,
        ),
        TileCounterKind.requestsAvailable => strings.tileRequestsAvailable(
          count,
        ),
        TileCounterKind.torrentsCompleted => strings.tileTorrentsCompleted(
          count,
        ),
        TileCounterKind.downSpeed => strings.tileDownSpeed(
          formatSpeed(context, count),
        ),
        TileCounterKind.upSpeed => strings.tileUpSpeed(
          formatSpeed(context, count),
        ),
      };
    }

    final label = [
      statusText == null
          ? strings.tileLabelPlain(serviceName, info.instance.name)
          : strings.tileLabel(serviceName, info.instance.name, statusText),
      for (final counter in info.counters)
        if (counter.count != null) counterText(counter),
    ].join(', ');

    return Semantics(
      button: true,
      label: label,
      hint: strings.tileHint(info.instance.name),
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 96),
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
                              style: theme.textTheme.titleMedium,
                            ),
                            Text(
                              info.instance.name,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (statusIcon != null && statusText != null) ...[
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
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (info.counters.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    for (final counter in info.counters)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          counterText(counter),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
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
