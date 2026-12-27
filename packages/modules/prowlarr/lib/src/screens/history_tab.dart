import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import '../models/history_records.dart';
import 'history_controller.dart';
import 'history_indexers_sheet.dart';
import 'indexer_figures.dart' show responseText;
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

  var _apps = const <String, String>{};

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ValueListenableBuilder(
      valueListenable: widget.filter,
      builder: (context, filter, _) => _HistoryView(
        source: widget.source,
        filter: filter,
        apps: _apps,
        onFilter: (changed) => widget.filter.value = changed,
        onApps: (apps) => setState(() => _apps = apps),
      ),
    );
  }
}

class _HistoryView extends ConsumerWidget {
  const _HistoryView({
    required this.source,
    required this.filter,
    required this.apps,
    required this.onFilter,
    required this.onApps,
  });

  final ProwlarrSource source;
  final IndexerHistoryFilter filter;
  final Map<String, String> apps;
  final ValueChanged<IndexerHistoryFilter> onFilter;
  final ValueChanged<Map<String, String>> onApps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ProwlarrLocalizations.of(context);
    final provider = historyProvider((source, filter));
    final loaded = switch (ref.watch(provider)) {
      ViewData(:final value) => value.events,
      _ => const <IndexerEvent>[],
    };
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Filters(
                      source: source,
                      filter: filter,
                      appsOn: apps.isNotEmpty,
                      onFilter: onFilter,
                      onClear: () {
                        onFilter(const IndexerHistoryFilter());
                        onApps(const {});
                      },
                      onRefresh: () => unawaited(refresh()),
                    ),
                    _Apps(events: loaded, chosen: apps, onChanged: onApps),
                  ],
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: refresh,
                child: StateScaffold<HistoryList>(
                  state: ref.watch(provider),
                  onRetry: () => unawaited(refresh()),
                  builder: (context, list, {required isStale}) {
                    final shown = appFiltered(list.events, apps);
                    final entries = dayEntries<IndexerEvent>(
                      shown,
                      dateOf: (event) => event.date,
                      flagged: (event) => !event.successful,
                    );
                    final partial = list.hasMore || list.moreFailure != null;
                    final lead = shown.isEmpty ? 1 : 0;
                    return ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.only(
                        bottom: 8 + MediaQuery.viewPaddingOf(context).bottom,
                      ),
                      itemCount: lead + entries.length + (partial ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index < lead) {
                          final plain = filter.isEmpty && apps.isEmpty;
                          return Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: margin,
                              vertical: 16,
                            ),
                            child: EmptyStateBody(
                              icon: plain
                                  ? Icons.history
                                  : Icons.filter_alt_off_outlined,
                              message: switch ((plain, isStale)) {
                                (true, false) => strings.historyNone,
                                (true, true) => strings.historyNoneStale,
                                (false, false) => strings.historyNoneFiltered,
                                (false, true) =>
                                  strings.historyNoneFilteredStale,
                              },
                              note: plain && !isStale
                                  ? strings.historyNoneNote
                                  : null,
                              actions: [
                                if (!plain)
                                  EmptyAction(
                                    icon: Icons.clear_all,
                                    label: strings.historyFiltersClear,
                                    onPressed: () {
                                      onFilter(const IndexerHistoryFilter());
                                      onApps(const {});
                                    },
                                  ),
                              ],
                            ),
                          );
                        }
                        final at = index - lead;
                        if (at >= entries.length) {
                          return _More(
                            list: list,
                            margin: margin,
                            onMore: () => unawaited(controller.loadMore()),
                          );
                        }
                        return switch (entries[at]) {
                          DayStart(:final day, :final count, :final flagged) =>
                            DayHeading(
                              dayHeadingText(context, day),
                              key: ValueKey(('day', day)),
                              count: count,
                              partial: partial,
                              flagged: flagged == 0
                                  ? null
                                  : UiLocalizations.of(context)
                                        .dayFailed(flagged),
                            ),
                          DayRow(:final item) => _EventTile(
                            item,
                            indexer: names[item.indexerId],
                            margin: margin,
                            key: ValueKey(item.id),
                          ),
                        };
                      },
                    );
                  },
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
    required this.appsOn,
    required this.onFilter,
    required this.onClear,
    required this.onRefresh,
  });

  final ProwlarrSource source;
  final IndexerHistoryFilter filter;
  final bool appsOn;
  final ValueChanged<IndexerHistoryFilter> onFilter;
  final VoidCallback onClear;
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
        if (!filter.isEmpty || appsOn)
          TextButton(
            onPressed: onClear,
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

List<IndexerEvent> appFiltered(
  List<IndexerEvent> events,
  Map<String, String> apps,
) => apps.isEmpty
    ? events
    : [
        for (final event in events)
          if (event.app != null && apps.containsKey(appKey(event.app!))) event,
      ];

String appKey(String app) => app.toLowerCase();

List<String> appsOf(List<IndexerEvent> events, Map<String, String> chosen) {
  final names = <String, String>{};
  for (final event in events) {
    if (event.app case final app?) names.putIfAbsent(appKey(app), () => app);
  }
  for (final MapEntry(:key, :value) in chosen.entries) {
    names.putIfAbsent(key, () => value);
  }
  final sorted = names.entries.toList()
    ..sort((a, b) {
      final order = a.key.compareTo(b.key);
      return order != 0 ? order : a.value.compareTo(b.value);
    });
  return [for (final entry in sorted) entry.value];
}

class _Apps extends StatelessWidget {
  const _Apps({
    required this.events,
    required this.chosen,
    required this.onChanged,
  });

  final List<IndexerEvent> events;
  final Map<String, String> chosen;
  final ValueChanged<Map<String, String>> onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final theme = Theme.of(context);
    final apps = appsOf(events, chosen);
    if (apps.isEmpty) return const SizedBox.shrink();
    final shown = appFiltered(events, chosen).length;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              strings.historyAppsHeading,
              style: theme.textTheme.titleSmall,
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final app in apps)
                WrappingChip.filter(
                  label: serverText(app) ?? '',
                  selected: chosen.containsKey(appKey(app)),
                  onSelected: (on) => onChanged(
                    on
                        ? {...chosen, appKey(app): app}
                        : {
                            for (final entry in chosen.entries)
                              if (entry.key != appKey(app))
                                entry.key: entry.value,
                          },
                  ),
                ),
            ],
          ),
          Semantics(
            liveRegion: true,
            child: Text(
              strings.historyAppsLoaded(shown, events.length),
              style: theme.textTheme.bodySmall,
            ),
          ),
          Text(strings.historyAppsFilterNote, style: theme.textTheme.bodySmall),
        ],
      ),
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
    final warning = ItemStateColors.ofContext(context).needsAttention;
    final took = event.elapsedMs;
    final iconSize = MediaQuery.textScalerOf(context).scale(16);
    final lines = [
      if (indexer != null)
        strings.historyIndexer(indexer!)
      else if (event.indexerId case final id?)
        strings.historyIndexerNumber(id),
      if (serverText(event.app) case final app?) strings.historyAskedBy(app),
      if (event.queryType case final type?) strings.historySearchKind(type),
      if (serverText(event.query) case final query?)
        strings.historyQueryText(query),
      if (serverText(event.title) case final title?)
        strings.historyGrabTitle(title),
      if (event.results case final results?) strings.historyResults(results),
      if (serverText(event.client) case final client?)
        strings.historyClient(client),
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
              Text(
                formatTime(context, event.date),
                semanticsLabel: formatSpokenWhen(context, event.date),
              ),
              if (took != null)
                event.slow
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          color: warning.container,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: warning.accent),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.warning_amber,
                                size: iconSize,
                                color: warning.accent,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  strings.historyTook(
                                    'slow',
                                    responseText(strings, took),
                                  ),
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: warning.onContainer,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.timer_outlined,
                            size: iconSize,
                            color: tone.accent,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              strings.historyTook(
                                'normal',
                                responseText(strings, took),
                              ),
                            ),
                          ),
                        ],
                      ),
            ],
          ),
        ),
      ),
    );
  }
}
