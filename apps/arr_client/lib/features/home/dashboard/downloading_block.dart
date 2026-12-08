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

class DownloadingBlock extends StatelessWidget {
  const DownloadingBlock({
    required this.instanceId,
    this.movies = false,
    this.music = false,
    super.key,
  });

  final String instanceId;
  final bool movies;
  final bool music;

  @override
  Widget build(BuildContext context) =>
      QueueWatch(child: _Downloading(instanceId, movies, music));
}

class _Downloading extends ConsumerWidget {
  const _Downloading(this.instanceId, this.movies, this.music);

  final String instanceId;
  final bool movies;
  final bool music;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final queue = ref.watch(
      queueProvider.select((state) => state.queue(instanceId)),
    );
    if (queue == null) return const SliverToBoxAdapter();
    final items = queue.items;
    final split = movies || music;
    final shown = [
      for (final item in [...?items])
        if (!split || QueueEffect.of(item) != QueueEffect.needsAttention) item,
    ].take(dashboardCardLimit).toList();
    if (split && shown.isEmpty && (items?.isNotEmpty ?? false)) {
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
                  artwork: music
                      ? item.album != null
                      : !movies || item.movie != null,
                  music: music,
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
    required this.music,
    super.key,
  });

  final String instanceId;
  final QueueItem item;
  final bool artwork;
  final bool music;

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
    final detail = progress.isEmpty ? queueStateLabel(strings, item) : progress;
    return StateCard(
      tone: tone,
      width: _cellWidth,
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
          : music
          ? CoverThumbnail(
              instanceId: instanceId,
              images: queueImages(item) ?? const [],
              width: _cellWidth - StateAccent.barWidth,
            )
          : EpisodeThumbnail(
              instanceId: instanceId,
              images: queueImages(item) ?? const [],
              title: title,
              width: _cellWidth - StateAccent.barWidth,
            ),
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
