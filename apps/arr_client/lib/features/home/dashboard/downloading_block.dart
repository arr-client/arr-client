library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/navigation/locations.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../activity/queue/queue_controller.dart';
import '../../activity/queue/queue_instance_notice.dart';
import '../../activity/queue/queue_labels.dart';
import '../../activity/queue/queue_watch.dart';
import '../../artwork/row_thumbnail.dart';
import '../home_section.dart';
import 'dashboard_card.dart';
import 'dashboard_logic.dart';

const _cellWidth = 240.0;

const _bookCellWidth = 160.0;

class DownloadingBlock extends StatelessWidget {
  const DownloadingBlock({
    required this.instanceId,
    this.kind = MediaKind.series,
    this.quiet = false,
    super.key,
  });

  final String instanceId;
  final MediaKind kind;
  final bool quiet;

  @override
  Widget build(BuildContext context) =>
      QueueWatch(child: _Downloading(instanceId, kind, quiet));
}

class _Downloading extends ConsumerWidget {
  const _Downloading(this.instanceId, this.kind, this.quiet);

  final String instanceId;
  final MediaKind kind;
  final bool quiet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final queue = ref.watch(
      queueProvider.select((state) => state.queue(instanceId)),
    );
    if (queue == null) return const SliverToBoxAdapter();
    final items = queue.items;
    final split = kind != MediaKind.series;
    final shown = [
      for (final item in [...?items])
        if (!split || QueueEffect.of(item) != QueueEffect.needsAttention) item,
    ].take(dashboardCardLimit).toList();
    if (split && shown.isEmpty && (items?.isNotEmpty ?? false)) {
      return const SliverToBoxAdapter();
    }
    if (quiet && shown.isEmpty && items != null && !queue.isStale) {
      return const SliverToBoxAdapter();
    }

    return HomeSection(
      title: strings.dashboardDownloadingNow,
      children: [
        if (items == null || queue.isStale)
          QueueInstanceNotice(
            queue: queue,
            onRetry: () =>
                unawaited(ref.read(queueProvider.notifier).retry(instanceId)),
          ),
        if (shown.isNotEmpty)
          DashboardRail(
            children: [
              for (final item in shown)
                _DownloadCell(
                  key: ValueKey(item.id),
                  instanceId: instanceId,
                  item: item,
                  artwork: switch (kind) {
                    MediaKind.album => item.album != null,
                    MediaKind.movie => item.movie != null,
                    MediaKind.book => queueImages(item) != null,
                    _ => true,
                  },
                  kind: kind,
                ),
            ],
          ),
        if (items != null && items.isEmpty && !queue.isStale)
          HomeNote(strings.queueEmpty),
      ],
    );
  }
}

class _DownloadCell extends StatelessWidget {
  const _DownloadCell({
    required this.instanceId,
    required this.item,
    required this.artwork,
    required this.kind,
    super.key,
  });

  final String instanceId;
  final QueueItem item;
  final bool artwork;
  final MediaKind kind;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final state = queueItemState(item);
    final tone = state.tone(context);
    final title = queueName(strings, item);
    final waiting = isWaitingRelease(item);
    final progress = [
      if (!waiting) queuePercent(context, item.progress),
      ?queueTimeLabel(context, item),
    ].join(' · ');
    final detail = progress.isEmpty
        ? queueNeedsLook(item)
              ? queueAttentionLine(strings, item)
              : queueCalmState(strings, item)
        : progress;
    final width = kind == MediaKind.book ? _bookCellWidth : _cellWidth;
    return StateCard(
      tone: tone,
      width: width,
      label: strings.dashboardCardLabel(
        title,
        detail,
        state.stateLabel(UiLocalizations.of(context)),
      ),
      onTap: () => unawaited(
        context.push<void>(queueEntryLocation(instanceId, item.id)),
      ),
      title: title,
      subtitle: item.movie == null ? null : queueTitle(strings, item),
      when: detail,
      thumbnail: !artwork
          ? null
          : switch (kind) {
              MediaKind.album => CoverThumbnail(
                instanceId: instanceId,
                images: queueImages(item) ?? const [],
                width: width - StateAccent.barWidth,
              ),
              MediaKind.book => PosterThumbnail(
                instanceId: instanceId,
                kind: kind,
                images: queueImages(item) ?? const [],
                title: title,
                width: width - StateAccent.barWidth,
              ),
              _ => EpisodeThumbnail(
                instanceId: instanceId,
                images: queueImages(item) ?? const [],
                title: title,
                width: width - StateAccent.barWidth,
              ),
            },
      badge: StateBadge.item(context, state, announce: false),
      extra: waiting
          ? null
          : ExcludeSemantics(
              child: LinearProgressIndicator(
                value: item.progress,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
                color: tone.accent,
                backgroundColor: Theme.of(context).colorScheme.surface,
              ),
            ),
      word: state.needsWord ? ItemStateLine(state) : null,
    );
  }
}
