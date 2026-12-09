import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import '../models/history_records.dart';
import 'history_controller.dart';
import 'history_indexers_sheet.dart';
import 'prowlarr_source.dart';
import 'search_controller.dart';

class HistoryTab extends ConsumerStatefulWidget {
  const HistoryTab({required this.source, required this.filter, super.key});

  final ProwlarrSource source;

  final ValueNotifier<IndexerHistoryFilter> filter;

  @override
  ConsumerState<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends ConsumerState<HistoryTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ValueListenableBuilder(
      valueListenable: widget.filter,
      builder: (context, filter, _) => _HistoryView(
        source: widget.source,
        filter: filter,
        onFilter: (changed) => widget.filter.value = changed,
      ),
    );
  }
}

class _HistoryView extends ConsumerWidget {
  const _HistoryView({
    required this.source,
    required this.filter,
    required this.onFilter,
  });

  final ProwlarrSource source;
  final IndexerHistoryFilter filter;
  final ValueChanged<IndexerHistoryFilter> onFilter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ProwlarrLocalizations.of(context);
    final provider = historyProvider((source, filter));
    final controller = ref.read(provider.notifier);
    Future<void> refresh() => controller.refresh();
    final names = switch (ref.watch(indexersProvider(source))) {
      ViewData(:final value) => {
        for (final indexer in value) indexer.id: serverText(indexer.name),
      },
      _ => const <int, String?>{},
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: constraints.maxHeight / 2),
              child: SingleChildScrollView(
                primary: false,
                padding: EdgeInsets.symmetric(horizontal: margin, vertical: 8),
                child: _Filters(
                  source: source,
                  filter: filter,
                  onFilter: onFilter,
                  onRefresh: () => unawaited(refresh()),
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: refresh,
                child: StateScaffold<HistoryList>(
                  state: ref.watch(provider),
                  onRetry: () => unawaited(refresh()),
                  builder: (context, list, {required isStale}) => ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.only(
                      bottom: 8 + MediaQuery.viewPaddingOf(context).bottom,
                    ),
                    children: [
                      if (list.events.isEmpty)
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: margin,
                            vertical: 16,
                          ),
                          child: Text(
                            filter.isEmpty
                                ? strings.historyNone
                                : strings.historyNoneFiltered,
                          ),
                        ),
                      for (final event in list.events)
                        _EventTile(
                          event,
                          indexer: names[event.indexerId],
                          margin: margin,
                          key: ValueKey(event.id),
                        ),
                      if (list.hasMore || list.moreFailure != null)
                        _More(
                          list: list,
                          margin: margin,
                          onMore: () => unawaited(controller.loadMore()),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Filters extends ConsumerWidget {
  const _Filters({
    required this.source,
    required this.filter,
    required this.onFilter,
    required this.onRefresh,
  });

  final ProwlarrSource source;
  final IndexerHistoryFilter filter;
  final ValueChanged<IndexerHistoryFilter> onFilter;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ProwlarrLocalizations.of(context);
    String word(IndexerEventKind kind) => switch (kind) {
      IndexerEventKind.grabbed => strings.historyKindGrab,
      IndexerEventKind.query => strings.historyKindQuery,
      IndexerEventKind.rss => strings.historyKindRss,
      IndexerEventKind.auth => strings.historyKindAuth,
      IndexerEventKind.info => strings.historyKindInfo,
      IndexerEventKind.unknown => strings.historyUnknownKind,
    };
    final chosen = filter.indexerIds.length;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        WrappingChip.choice(
          label: strings.historyKindAll,
          selected: filter.kind == null,
          onSelected: (_) => onFilter(filter.copyWith(clearKind: true)),
        ),
        for (final kind in IndexerEventKind.filterable)
          WrappingChip.choice(
            label: word(kind),
            selected: filter.kind == kind,
            onSelected: (_) => onFilter(filter.copyWith(kind: kind)),
          ),
        WrappingChip.filter(
          label: strings.historyFailedOnly,
          selected: filter.failedOnly,
          onSelected: (on) => onFilter(filter.copyWith(failedOnly: on)),
        ),
        TextButton.icon(
          onPressed: () => unawaited(
            showHistoryIndexers(
              context,
              source: source,
              chosen: filter.indexerIds,
              onChanged: (ids) => onFilter(filter.copyWith(indexerIds: ids)),
            ),
          ),
          icon: const Icon(Icons.dns_outlined),
          label: Text(
            chosen == 0
                ? strings.historyIndexers
                : strings.historyIndexersOn(chosen),
          ),
        ),
        if (!filter.isEmpty)
          TextButton(
            onPressed: () => onFilter(const IndexerHistoryFilter()),
            child: Text(strings.historyFiltersClear),
          ),
        IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: strings.historyRefresh,
          onPressed: onRefresh,
        ),
      ],
    );
  }
}

class _More extends StatelessWidget {
  const _More({required this.list, required this.margin, required this.onMore});

  final HistoryList list;
  final double margin;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: margin, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (list.moreFailure case final failure?) ...[
            Semantics(
              liveRegion: true,
              child: Text(strings.historyOlderFailed),
            ),
            Text(failureMessage(context, failure)),
          ],
          if (list.loadingMore)
            Center(
              child: CircularProgressIndicator(
                semanticsLabel: UiLocalizations.of(context).loading,
              ),
            )
          else
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: onMore,
                child: Text(
                  list.moreFailure == null
                      ? strings.historyShowOlder
                      : UiLocalizations.of(context).retry,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile(
    this.event, {
    required this.indexer,
    required this.margin,
    super.key,
  });

  final IndexerEvent event;
  final String? indexer;
  final double margin;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final theme = Theme.of(context);
    final (label, icon) = switch (event.kind) {
      IndexerEventKind.grabbed => (
        strings.historyKindGrab,
        Icons.download_outlined,
      ),
      IndexerEventKind.query => (strings.historyKindQuery, Icons.search),
      IndexerEventKind.rss => (strings.historyKindRss, Icons.rss_feed),
      IndexerEventKind.auth => (
        strings.historyKindAuth,
        Icons.vpn_key_outlined,
      ),
      IndexerEventKind.info => (strings.historyKindInfo, Icons.info_outline),
      IndexerEventKind.unknown => (
        serverText(event.rawKind) ?? strings.historyUnknownKind,
        Icons.help_outline,
      ),
    };
    final state = switch ((event.successful, event.kind)) {
      (false, _) => ItemState.missing,
      (true, IndexerEventKind.grabbed) => ItemState.downloading,
      (true, IndexerEventKind.query) => ItemState.downloaded,
      (true, _) => ItemState.unmonitored,
    };
    final tone = ItemStateColors.ofContext(context).of(state);
    final lines = [
      if (indexer != null)
        strings.historyIndexer(indexer!)
      else if (event.indexerId case final id?)
        strings.historyIndexerNumber(id),
      if (serverText(event.query) case final query?)
        strings.historyQueryText(query),
      if (serverText(event.title) case final title?)
        strings.historyGrabTitle(title),
      if (event.results case final results?) strings.historyResults(results),
      if (serverText(event.client) case final client?)
        strings.historyClient(client),
      strings.historyWhen(
        formatDay(context, event.date),
        formatTime(context, event.date),
      ),
    ];
    return StateAccent(
      state: state,
      child: MergeSemantics(
        child: ListTile(
          contentPadding: EdgeInsetsDirectional.only(start: 12, end: margin),
          tileColor: tone.container,
          titleAlignment: ListTileTitleAlignment.top,
          leading: Icon(icon, color: tone.accent),
          title: Text(label),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                event.successful
                    ? strings.historyOutcomeOk
                    : strings.historyOutcomeFailed,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: tone.onContainer,
                  fontWeight: FontWeight.bold,
                ),
              ),
              for (final line in lines) Text(line),
            ],
          ),
        ),
      ),
    );
  }
}
