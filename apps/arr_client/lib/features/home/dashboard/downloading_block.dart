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
    super.key,
  });

  final String instanceId;
  final bool movies;

  @override
  Widget build(BuildContext context) =>
      QueueWatch(child: _Downloading(instanceId, movies));
}

class _Downloading extends ConsumerWidget {
  const _Downloading(this.instanceId, this.movies);

  final String instanceId;
  final bool movies;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final queue = ref.watch(
      queueProvider.select((state) => state.queue(instanceId)),
    );
    if (queue == null) return const SliverToBoxAdapter();
    final items = queue.items;
    final shown = [
      for (final item in [...?items])
        if (!movies || QueueEffect.of(item) != QueueEffect.needsAttention) item,
    ].take(dashboardCardLimit).toList();
    if (movies && shown.isEmpty && (items?.isNotEmpty ?? false)) {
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
                  artwork: !movies,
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
    super.key,
  });

  final String instanceId;
  final QueueItem item;
  final bool artwork;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final state = queueItemState(item);
    final tone = state.tone(context);
    final title = queueTitle(strings, item);
    final waiting = isWaitingRelease(item);
    final progress = [
      if (!waiting) queuePercent(context, item.progress),
      ?queueTimeLabel(context, item),
    ].join(' · ');
    final detail = progress.isEmpty ? queueStateLabel(strings, item) : progress;
    return DashboardCard(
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (artwork)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: StateAccent.barWidth,
              ),
              child: EpisodeThumbnail(
                instanceId: instanceId,
                images: item.episode?.images ?? const [],
                title: title,
                width: _cellWidth - StateAccent.barWidth,
              ),
            ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              12 + StateAccent.barWidth,
              8,
              12,
              4,
            ),
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleSmall,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Spacer(),
          if (!waiting)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                12 + StateAccent.barWidth,
                4,
                12,
                4,
              ),
              child: ExcludeSemantics(
                child: LinearProgressIndicator(
                  value: item.progress,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  color: tone.accent,
                  backgroundColor: tone.container,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              12 + StateAccent.barWidth,
              4,
              12,
              4,
            ),
            child: Text(
              [
                queueStateLabel(strings, item),
                if (progress.isNotEmpty) progress,
              ].join(' · '),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              12 + StateAccent.barWidth,
              4,
              12,
              12,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: ItemStateLine(state),
            ),
          ),
        ],
      ),
    );
  }
}
