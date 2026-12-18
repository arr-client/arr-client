import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/destinations.dart';
import '../../app/navigation/locations.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../activity/queue/client_progress_controller.dart';
import '../activity/queue/client_progress_for.dart';
import '../activity/queue/client_progress_notice.dart';
import '../activity/queue/client_progress_watch.dart';
import '../activity/queue/download_totals.dart';
import '../activity/queue/download_totals_line.dart';
import '../activity/queue/queue_controller.dart';
import '../activity/queue/queue_entry_summary.dart';
import '../activity/queue/queue_instance_notice.dart';
import '../activity/queue/queue_labels.dart';
import '../activity/queue/queue_leading.dart';
import '../activity/queue/queue_watch.dart';
import 'home_section.dart';

class ActiveDownloadsSection extends ConsumerWidget {
  const ActiveDownloadsSection({this.instanceId, super.key});

  final String? instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloading = ref
        .watch(queueProvider)
        .queues
        .where(
          (queue) =>
              instanceId == null || queue.instance.instance.id == instanceId,
        )
        .any(
          (queue) => (queue.items ?? const <QueueItem>[]).any(
            (item) => QueueEffect.of(item) == QueueEffect.downloading,
          ),
        );
    return QueueWatch(
      child: ClientProgressWatch(
        enabled: downloading,
        child: _Downloads(instanceId),
      ),
    );
  }
}

class _Downloads extends ConsumerWidget {
  const _Downloads(this.instanceId);

  final String? instanceId;

  static int _rank(QueueItem item) =>
      QueueEffect.of(item) != QueueEffect.needsAttention
      ? 2
      : switch (queueShownSeverity(item)) {
          QueueSeverity.error => 0,
          _ => 1,
        };

  static List<(InstanceQueue, QueueItem)> _worstFirst(
    List<(InstanceQueue, QueueItem)> rows,
  ) {
    final indexed = rows.indexed.toList()
      ..sort((a, b) {
        final order = _rank(a.$2.$2).compareTo(_rank(b.$2.$2));
        return order != 0 ? order : a.$1.compareTo(b.$1);
      });
    return [for (final (_, row) in indexed) row];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final queues = [
      for (final queue in ref.watch(queueProvider).queues)
        if (instanceId == null || queue.instance.instance.id == instanceId)
          queue,
    ];
    if (queues.isEmpty) return const SliverToBoxAdapter();
    final all = [
      for (final queue in queues)
        for (final item in queue.items ?? const <QueueItem>[]) (queue, item),
    ];
    final shown = _worstFirst([
      for (final queue in queues)
        ..._worstFirst([
          for (final item in queue.items ?? const <QueueItem>[]) (queue, item),
        ]).take(homeRowLimit),
    ]);
    final left = all.length - shown.length;
    final progress = ref.watch(clientProgressProvider);
    final totals = DownloadTotals.of(all, progress);

    return HomeSection(
      title: strings.homeActiveDownloads,
      children: [
        DownloadTotalsLine(
          totals: totals,
          padding: ListTileTheme.of(context).contentPadding ?? EdgeInsets.zero,
        ),
        for (final queue in queues)
          if (queue.items == null || queue.isStale)
            QueueInstanceNotice(
              key: ValueKey(queue.instance.instance.id),
              queue: queue,
              onRetry: () => unawaited(
                ref
                    .read(queueProvider.notifier)
                    .retry(queue.instance.instance.id),
              ),
            ),
        for (final (queue, item) in shown)
          StateAccent(
            key: ValueKey((queue.instance.instance.id, item.id)),
            state: queueItemState(item),
            child: ListTile(
              tileColor: StateAccent.tint(context, queueItemState(item)),
              leading: queueLeading(
                context,
                instanceId: queue.instance.instance.id,
                item: item,
                images: queueImages(item) ?? const [],
                name: queueName(strings, item),
              ),
              title: Text(
                queueName(strings, item),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: QueueEntrySummary(
                item: item,
                instanceName: queues.length > 1
                    ? queue.instance.instance.name
                    : null,
                clientProgress: clientLinesFor(progress, queue, item),
              ),
              onTap: () => unawaited(
                context.push<void>(
                  queueEntryLocation(queue.instance.instance.id, item.id),
                ),
              ),
            ),
          ),
        if (shown.any((row) => expectsClientProgress(row.$2)))
          for (final client in progress.clients)
            if (client.failure case final failure?)
              ClientProgressNotice(
                key: ValueKey(('client', client.instance.instance.id)),
                client: progress.nameOf(client.instance.instance.id),
                failure: failure,
                onRetry: () => unawaited(
                  ref
                      .read(clientProgressProvider.notifier)
                      .retry(client.instance.instance.id),
                ),
              ),
        if (all.isEmpty && queues.any((queue) => queue.items != null))
          HomeNote(
            queues.every((queue) => queue.items != null && !queue.isStale)
                ? strings.queueEmpty
                : strings.homeNoQueueKnown,
          ),
        if (left > 0) HomeNote(strings.homeMoreNotShown(left)),
        HomeSectionLink(
          label: left > 0
              ? strings.homeAllQueue(all.length)
              : strings.homeOpenQueue,
          onPressed: () =>
              context.go(destinationLocation(AppDestination.activity)),
        ),
      ],
    );
  }
}
