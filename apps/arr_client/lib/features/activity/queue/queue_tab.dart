import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/navigation/destination_panes.dart';
import '../../../app/navigation/locations.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../artwork/row_thumbnail.dart';
import 'client_progress_controller.dart';
import 'client_progress_lines.dart';
import 'client_progress_notice.dart';
import 'client_progress_watch.dart';
import 'queue_actions.dart';
import 'queue_controller.dart';
import 'queue_controls.dart';
import 'queue_entry_summary.dart';
import 'queue_instance_notice.dart';
import 'queue_labels.dart';
import 'queue_view_controller.dart';
import 'queue_watch.dart';
import 'seen_alerts_controller.dart';

class QueueTab extends StatelessWidget {
  const QueueTab({super.key});

  @override
  Widget build(BuildContext context) =>
      const QueueWatch(child: ClientProgressWatch(child: _QueueList()));
}

class _QueueList extends ConsumerStatefulWidget {
  const _QueueList();

  @override
  ConsumerState<_QueueList> createState() => _QueueListState();
}

class _QueueListState extends ConsumerState<_QueueList> {
  Set<QueueKey>? _selected;

  void _select(Set<QueueKey>? selected) => setState(() => _selected = selected);

  void _toggle(QueueKey key) {
    final selected = {...?_selected};
    if (!selected.remove(key)) selected.add(key);
    _select(selected);
  }

  Future<void> _markSeen(int count) async {
    final strings = AppLocalizations.of(context);
    final controller = ref.read(seenAlertsProvider.notifier);
    final shown = controller.current();
    final confirmed = await showConfirmDialog(
      context,
      title: strings.queueAlertsConfirmTitle,
      target: strings.queueAlertsAttention(count),
      consequence: strings.queueAlertsLocalOnly,
      confirmLabel: strings.queueAlertsMarkSeen,
      destructive: false,
    );
    if (confirmed && mounted) unawaited(controller.markAll(shown));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final queues = ref.watch(queueProvider).queues;
    final controller = ref.read(queueProvider.notifier);
    final progress = ref.watch(clientProgressProvider);
    final progressController = ref.read(clientProgressProvider.notifier);
    final panes = ListDetail.of(context);

    if (queues.isNotEmpty &&
        queues.every((q) => q.items == null && q.failure == null)) {
      return Center(
        child: CircularProgressIndicator(
          semanticsLabel: UiLocalizations.of(context).loading,
        ),
      );
    }

    final all = <(InstanceQueue, QueueItem)>[
      for (final queue in queues)
        for (final item in queue.items ?? const <QueueItem>[]) (queue, item),
    ];
    final view = ref.watch(queueViewProvider);
    final controlled = queues.any(
      (queue) => queueControls(queue.instance) != null,
    );
    final rows = controlled ? view.apply(all, (row) => row.$2) : all;
    final notices = [
      for (final queue in queues)
        if (queue.items == null || queue.isStale) queue,
    ];
    final present = {for (final (queue, item) in rows) _key(queue, item)};
    final selected = rows.isEmpty ? null : _selected?.intersection(present);
    final canRemove =
        selected != null &&
        selected.isNotEmpty &&
        rows.every(
          (row) =>
              !selected.contains(_key(row.$1, row.$2)) ||
              row.$1.canChange(row.$2.id),
        );

    final alerts = ref.watch(queueAlertsProvider);
    final head = <Widget>[
      if (alerts.count > 0 || alerts.seen > 0)
        _AlertsBar(
          alerts: alerts,
          onMarkSeen: () => unawaited(_markSeen(alerts.count)),
          onShowAgain: () =>
              unawaited(ref.read(seenAlertsProvider.notifier).showAgain()),
        ),
      if (controlled && all.isNotEmpty) QueueControlsBar(view: view),
      if (controlled && all.isNotEmpty && rows.isEmpty)
        _NoMatches(
          onClear: () =>
              ref.read(queueViewProvider.notifier).filter(const QueueFilter()),
        ),
      if (rows.isNotEmpty)
        _SelectionBar(
          count: selected?.length,
          onSelect: () => _select({}),
          onCancel: () => _select(null),
          onRefresh: () {
            unawaited(controller.refresh());
            unawaited(progressController.refresh());
          },
          onRemove: canRemove
              ? () => unawaited(
                  removeQueueEntries(
                    this.context,
                    ref,
                    selected,
                    onSent: () => _select(null),
                  ),
                )
              : null,
        ),
      for (final queue in notices)
        QueueInstanceNotice(
          key: ValueKey(queue.instance.instance.id),
          queue: queue,
          onRetry: () =>
              unawaited(controller.retry(queue.instance.instance.id)),
        ),
      if (rows.any((row) => expectsClientProgress(row.$2)))
        for (final client in progress.clients)
          if (client.failure case final failure?)
            ClientProgressNotice(
              key: ValueKey(('client', client.instance.instance.id)),
              client: progress.nameOf(client.instance.instance.id),
              failure: failure,
              onRetry: () => unawaited(
                progressController.retry(client.instance.instance.id),
              ),
            ),
    ];

    final Widget list;
    if (all.isEmpty && notices.isEmpty) {
      list = StateMessage(
        icon: Icons.inbox_outlined,
        message: strings.queueEmpty,
      );
    } else {
      list = ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: head.length + rows.length,
        itemBuilder: (context, index) {
          if (index < head.length) return head[index];
          final (queue, item) = rows[index - head.length];
          final key = _key(queue, item);
          final matched = progress.match(item);
          return _QueueRow(
            key: ValueKey(key),
            queue: queue,
            item: item,
            showInstance: queues.length > 1,
            clientProgress: matched == null
                ? null
                : ClientProgressLines(
                    progress: matched,
                    client: progress.nameOf(matched.instanceId),
                    wholeDownload: queue.goingWith(item).length > 1,
                  ),
            selected: selected?.contains(key),
            current: panes?.shown == _paneId(key),
            onToggle: () => _toggle(key),
            onOpen: () => openFromList(
              this.context,
              panes,
              id: _paneId(key),
              location: queueEntryLocation(key.instanceId, key.id),
            ),
            onGrab: () =>
                unawaited(grabQueueEntry(this.context, ref, queue, item)),
          );
        },
      );
    }

    return ListBack(
      active: selected != null,
      onBack: () => _select(null),
      child: RefreshIndicator(
        onRefresh: () {
          unawaited(progressController.refresh());
          return controller.refresh();
        },
        child: list,
      ),
    );
  }

  static PaneId _paneId(QueueKey key) =>
      (instanceId: key.instanceId, item: key.id);

  static QueueKey _key(InstanceQueue queue, QueueItem item) =>
      (instanceId: queue.instance.instance.id, id: item.id);
}

class _AlertsBar extends StatelessWidget {
  const _AlertsBar({
    required this.alerts,
    required this.onMarkSeen,
    required this.onShowAgain,
  });

  final QueueAlerts alerts;

  final VoidCallback onMarkSeen;
  final VoidCallback onShowAgain;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    final tone = ItemStateColors.ofContext(context)
        .of(alerts.errors > 0 ? ItemState.missing : ItemState.needsAttention);
    return Padding(
      padding: EdgeInsets.fromLTRB(margin, 8, margin, 0),
      child: Material(
        color: tone.container,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: tone.onContainer),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (alerts.count > 0)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.notification_important_outlined,
                        color: tone.onContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            strings.queueAlertsAttention(alerts.count),
                          ),
                        ),
                      ),
                    ],
                  ),
                if (alerts.seen > 0)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.visibility_off_outlined,
                        color: tone.onContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(strings.queueAlertsSeen(alerts.seen)),
                        ),
                      ),
                    ],
                  ),
                Wrap(
                  spacing: 8,
                  children: [
                    if (alerts.count > 0)
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: tone.onContainer,
                        ),
                        onPressed: onMarkSeen,
                        child: Text(strings.queueAlertsMarkSeen),
                      ),
                    if (alerts.seen > 0)
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: tone.onContainer,
                        ),
                        onPressed: onShowAgain,
                        child: Text(strings.queueAlertsShowAgain),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NoMatches extends StatelessWidget {
  const _NoMatches({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: margin, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(liveRegion: true, child: Text(strings.queueNoMatches)),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: onClear,
              child: Text(strings.queueClearFilters),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.count,
    required this.onSelect,
    required this.onCancel,
    required this.onRefresh,
    required this.onRemove,
  });

  final int? count;

  final VoidCallback onSelect;
  final VoidCallback onCancel;
  final VoidCallback onRefresh;

  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final count = this.count;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: count == null
            ? [
                IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: strings.queueRefresh,
                  onPressed: onRefresh,
                ),
                TextButton(
                  onPressed: onSelect,
                  child: Text(strings.queueSelect),
                ),
              ]
            : [
                Semantics(
                  liveRegion: true,
                  child: Text(strings.queueSelectedCount(count)),
                ),
                TextButton(
                  onPressed: onCancel,
                  child: Text(UiLocalizations.of(context).cancel),
                ),
                FilledButton.tonal(
                  onPressed: onRemove,
                  child: Text(strings.queueRemoveSelected),
                ),
              ],
      ),
    );
  }
}

class _QueueRow extends StatelessWidget {
  const _QueueRow({
    required this.queue,
    required this.item,
    required this.showInstance,
    required this.selected,
    required this.current,
    required this.onToggle,
    required this.onOpen,
    required this.onGrab,
    this.clientProgress,
    super.key,
  });

  final InstanceQueue queue;
  final QueueItem item;
  final bool showInstance;
  final ClientProgressLines? clientProgress;

  final bool? selected;

  final bool current;

  final VoidCallback onToggle;
  final VoidCallback onOpen;
  final VoidCallback onGrab;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final state = queueItemState(item);
    final title = Text(
      queueName(strings, item),
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    );
    final summary = QueueEntrySummary(
      item: item,
      instanceName: showInstance ? queue.instance.instance.name : null,
      clientProgress: clientProgress,
    );
    final images = queueImages(item);
    final instanceId = queue.instance.instance.id;
    final thumbnail = images == null
        ? null
        : StateLeading(
            thumbnail: switch (item) {
              QueueItem(album: != null) => CoverThumbnail(
                instanceId: instanceId,
                images: images,
              ),
              QueueItem(book: != null) => PosterThumbnail(
                instanceId: instanceId,
                kind: MediaKind.book,
                images: images,
              ),
              _ => EpisodeThumbnail(
                instanceId: instanceId,
                images: images,
                title: queueName(strings, item),
              ),
            },
            badge: StateBadge.item(context, state, announce: false),
          );
    if (selected case final selected?) {
      return StateAccent(
        state: state,
        child: CheckboxListTile(
          tileColor: StateAccent.tint(context, state),
          controlAffinity: ListTileControlAffinity.leading,
          value: selected,
          onChanged: (_) => onToggle(),
          title: title,
          subtitle: summary,
          secondary: thumbnail,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StateAccent(
          state: state,
          child: ListTile(
            leading: thumbnail,
            title: title,
            subtitle: summary,
            selected: current,
            selectedColor: Theme.of(context).colorScheme.onSecondaryContainer,
            selectedTileColor: Theme.of(context).colorScheme.secondaryContainer,
            tileColor: StateAccent.tint(context, state),
            onTap: onOpen,
            onLongPress: onToggle,
          ),
        ),
        if (item.status == QueueStatus.delayed)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextButton(
                onPressed: queue.canChange(item.id) ? onGrab : null,
                child: Text(
                  strings.queueGrabNow,
                  semanticsLabel: strings.queueGrabNowOf(
                    queueName(strings, item),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
