import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../../artwork/row_thumbnail.dart';
import 'activity_feed.dart';
import 'blocklist_removal.dart';
import 'feed_list.dart';
import 'history_controls.dart';
import 'history_filter_controller.dart';
import 'server_changes.dart';

class BlocklistScreen extends ConsumerStatefulWidget {
  const BlocklistScreen({super.key});

  @override
  ConsumerState<BlocklistScreen> createState() => _BlocklistScreenState();
}

const blocklistSelectAllCap = 2000;

class _BlocklistScreenState extends ConsumerState<BlocklistScreen> {
  Set<BlocklistKey>? _selected;

  bool? _visible;

  var _busy = false;
  var _reading = false;
  var _stopReading = false;

  @override
  void dispose() {
    _stopReading = true;
    super.dispose();
  }

  Future<void> _selectAll() async {
    if (_reading || _busy) return;
    final controller = ref.read(blocklistFeedProvider.notifier);
    final strings = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _reading = true;
      _stopReading = false;
    });
    var failed = false;
    while (mounted && !_stopReading) {
      final before = ref.read(blocklistFeedProvider);
      if (before.sources.any(
        (source) => source.refreshing || source.loadingMore,
      )) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        continue;
      }
      if (before.next.isEmpty || _loaded(before) >= blocklistSelectAllCap) {
        break;
      }
      await controller.loadMore();
      if (!mounted) return;
      final after = ref.read(blocklistFeedProvider);
      if (after.sources.any(
            (source) => source.moreFailure != null || source.failure != null,
          ) ||
          before.next.any(
            (source) => (after.source(source.id)?.page ?? 0) <= source.page,
          )) {
        failed = true;
        break;
      }
    }
    if (!mounted) return;
    final feed = ref.read(blocklistFeedProvider);
    final stopped = _stopReading;
    if (feed.sources.any(
      (source) => source.failure != null || source.moreFailure != null,
    )) {
      failed = true;
    }
    setState(() {
      _reading = false;
      _stopReading = false;
      if (!stopped && !failed) {
        _selected = {for (final row in feed.rows) _key(row)};
      }
    });
    if (failed) {
      messenger.showSnackBar(
        SnackBar(content: Text(strings.blocklistReadingFailed)),
      );
    }
  }

  static int _loaded(FeedState<BlocklistEntry> feed) =>
      feed.sources.fold(0, (sum, source) => sum + (source.items?.length ?? 0));

  static int? _total(FeedState<BlocklistEntry> feed) {
    var total = 0;
    for (final source in feed.sources) {
      final count = source.total;
      if (count == null) return null;
      total += count;
    }
    return total;
  }

  void _select(Set<BlocklistKey>? selected) =>
      setState(() => _selected = selected);

  void _toggle(BlocklistKey key) {
    final selected = {...?_selected};
    if (!selected.remove(key)) selected.add(key);
    _select(selected);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible && _visible == false) {
      scheduleMicrotask(() {
        if (mounted) {
          unawaited(ref.read(blocklistFeedProvider.notifier).refresh());
        }
      });
    }
    _visible = visible;
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final feed = ref.watch(blocklistFeedProvider);
    final changes = ref.watch(serverChangesProvider);
    final controller = ref.read(blocklistFeedProvider.notifier);
    final several = feed.sources.length > 1;
    final filtered = !ref.watch(blocklistFilterProvider).isEmpty;

    bool canRemove(FeedRow<BlocklistEntry> row) =>
        !row.source.isStale &&
        !changes.isSending(
          row.source.instance,
          ChangeKind.unblock,
          row.item.id,
        );
    final present = {for (final row in feed.rows) _key(row)};
    final selected = feed.rows.isEmpty
        ? null
        : _selected?.intersection(present);
    final canRemoveSelected =
        selected != null &&
        selected.isNotEmpty &&
        feed.rows.every(
          (row) => !selected.contains(_key(row)) || canRemove(row),
        );

    void remove(Set<BlocklistKey> keys) {
      if (_busy || _reading) return;
      setState(() => _busy = true);
      unawaited(
        removeBlocklistEntries(
          context,
          ref,
          keys,
          onSent: () => _select(null),
        ).whenComplete(() {
          if (mounted) setState(() => _busy = false);
        }),
      );
    }

    final total = _total(feed);
    final String selectAllLabel;
    if (total == null) {
      selectAllLabel = strings.blocklistSelectAll;
    } else if (total > blocklistSelectAllCap) {
      selectAllLabel = strings.blocklistSelectNewest(
        blocklistSelectAllCap,
        total,
      );
    } else {
      selectAllLabel = strings.blocklistSelectAllCount(total);
    }

    final list = FeedList<BlocklistEntry>(
      feed: feed,
      controller: controller,
      dateOf: (entry) => entry.date,
      emptyMessage: filtered
          ? strings.blocklistFilterNoMatches
          : strings.blocklistEmpty,
      older: (
        show: strings.blocklistShowOlder,
        failed: strings.blocklistOlderFailed,
        retry: strings.blocklistRetryOlder,
      ),
      head: [
        const BlocklistControlsBar(),
        if (feed.rows.isNotEmpty)
          _SelectionBar(
            count: selected?.length,
            onSelect: () => _select({}),
            selectAllLabel: selectAllLabel,
            reading: _reading
                ? strings.blocklistReading(
                    _loaded(feed),
                    total ?? _loaded(feed),
                  )
                : null,
            onSelectAll: () => unawaited(_selectAll()),
            onStopReading: () => setState(() => _stopReading = true),
            onCancel: () => _select(null),
            onRemove: canRemoveSelected && !_busy && !_reading
                ? () => remove(selected)
                : null,
          ),
      ],
      rowBuilder: (row) {
        final key = _key(row);
        return _EntryTile(
          key: ValueKey(key),
          entry: row.item,
          instanceName: several ? row.source.instance.instance.name : null,
          selected: selected?.contains(key),
          onToggle: () => _toggle(key),
          onRemove: canRemove(row) && !_busy && !_reading
              ? () => remove({key})
              : null,
        );
      },
    );

    return ListBack(
      active: selected != null,
      onBack: () => _select(null),
      child: Scaffold(
        appBar: AppBar(
          title: Text(strings.moreBlocklist),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: strings.blocklistRefresh,
              onPressed: feed.sources.any((source) => source.refreshing)
                  ? null
                  : () => unawaited(controller.refresh()),
            ),
          ],
        ),
        body: SafeArea(child: list),
      ),
    );
  }

  static BlocklistKey _key(FeedRow<BlocklistEntry> row) =>
      (instanceId: row.source.id, id: row.item.id);
}

class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.count,
    required this.onSelect,
    required this.selectAllLabel,
    required this.reading,
    required this.onSelectAll,
    required this.onStopReading,
    required this.onCancel,
    required this.onRemove,
  });

  final int? count;

  final VoidCallback onSelect;
  final String selectAllLabel;

  final String? reading;

  final VoidCallback onSelectAll;
  final VoidCallback onStopReading;
  final VoidCallback onCancel;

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
        children: reading != null
            ? [
                Semantics(liveRegion: true, child: Text(reading!)),
                TextButton(
                  onPressed: onStopReading,
                  child: Text(UiLocalizations.of(context).cancel),
                ),
              ]
            : count == null
            ? [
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
                TextButton(onPressed: onSelectAll, child: Text(selectAllLabel)),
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

class _EntryTile extends StatelessWidget {
  const _EntryTile({
    required this.entry,
    required this.instanceName,
    required this.selected,
    required this.onToggle,
    required this.onRemove,
    super.key,
  });

  final BlocklistEntry entry;

  final String? instanceName;

  final bool? selected;

  final VoidCallback onToggle;

  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final name = serverText(entry.sourceTitle) ?? strings.historyUntitled;
    final title = Text(name);
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          formatTime(context, entry.date),
          semanticsLabel: strings.historyDateAndTime(
            formatDay(context, entry.date),
            formatTime(context, entry.date),
          ),
        ),
        if (serverText(entry.reason) case final reason?)
          Text(strings.historyReason(reason)),
        if (serverText(entry.seriesTitle) case final name?)
          Text(switch (entry.subjectKind ?? entry.itemRef?.kind) {
            MediaKind.movie => strings.historyDetailMovie(name),
            MediaKind.book => strings.historyDetailBook(name),
            MediaKind.author => strings.historyDetailAuthor(name),
            MediaKind.album ||
            MediaKind.artist => strings.historyDetailArtist(name),
            _ => strings.historyDetailSeries(name),
          }),
        if (serverText(entry.quality?.name) case final quality?) Text(quality),
        if (entry.protocol != DownloadProtocol.unknown)
          Text(
            strings.blocklistProtocolOf(
              entry.protocol == DownloadProtocol.torrent
                  ? strings.queueTorrent
                  : strings.queueUsenet,
            ),
          ),
        if (serverText(entry.indexer) case final indexer?)
          Text(strings.historyIndexer(indexer)),
        if (instanceName case final instance?) Text(instance),
      ],
    );

    final subjectKind = entry.subjectKind ?? entry.itemRef?.kind;
    final poster = switch ((entry.itemRef, subjectKind)) {
      (final ref?, final kind?)
          when entry.images.isNotEmpty ||
              kind == MediaKind.movie ||
              kind == MediaKind.series =>
        ExcludeSemantics(
          child: PosterThumbnail(
            instanceId: ref.instanceId,
            kind: kind,
            images: entry.images,
            title: serverText(entry.seriesTitle),
          ),
        ),
      _ => null,
    };

    if (selected case final selected?) {
      return CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: selected,
        onChanged: (_) => onToggle(),
        secondary: poster,
        title: title,
        subtitle: details,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            titleAlignment: ListTileTitleAlignment.top,
            leading: poster ?? const Icon(Icons.block_outlined),
            title: title,
            subtitle: details,
            onLongPress: onToggle,
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: onRemove,
            child: Text(
              strings.blocklistRemoveConfirm(1),
              semanticsLabel: strings.blocklistRemoveOf(name),
            ),
          ),
        ),
      ],
    );
  }
}
