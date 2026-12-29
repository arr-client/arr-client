import 'dart:async';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/calendar_tiles.dart' show openItem;
import '../library/empty_next_steps.dart';
import '../library/manage/bulk_dispatch.dart' show selectionAfterSent;
import '../search/search_wall.dart' show searchWallShape;
import 'wanted_controller.dart';
import 'wanted_layout.dart';
import 'wanted_monitor.dart';
import 'wanted_query.dart';
import 'wanted_quick.dart';
import 'wanted_search.dart';
import 'wanted_tile.dart';
import 'wanted_toolbar.dart';
import 'wanted_totals.dart';
import 'wanted_wall.dart';

class WantedView extends ConsumerStatefulWidget {
  const WantedView({required this.kind, super.key});

  final WantedKind kind;

  @override
  ConsumerState<WantedView> createState() => _WantedViewState();
}

class _WantedViewState extends ConsumerState<WantedView>
    with AutomaticKeepAliveClientMixin {
  Set<ItemRef>? _selected;

  @override
  bool get wantKeepAlive => true;

  TabController? _tabs;

  bool get _shown => _tabs?.index == widget.kind.index;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tabs = DefaultTabController.of(context);
    if (identical(tabs, _tabs)) return;
    _tabs?.removeListener(_tabChanged);
    _tabs = tabs..addListener(_tabChanged);
  }

  @override
  void dispose() {
    _tabs?.removeListener(_tabChanged);
    super.dispose();
  }

  void _tabChanged() => setState(() {});

  void _select(Set<ItemRef>? selected) => setState(() => _selected = selected);

  void _toggle(ItemRef item) {
    final selected = {...?_selected};
    if (!selected.remove(item)) selected.add(item);
    _select(selected);
  }

  var _changing = false;

  Future<void> _monitor(List<SearchBatch> chosen, bool monitored) async {
    setState(() => _changing = true);
    try {
      await monitorWanted(
        context,
        ref,
        chosen,
        monitored: monitored,
        onSent: (sent) {
          if (!mounted) return;
          _select(selectionAfterSent(_selected, sent));
        },
        onRefresh: _reload,
      );
    } finally {
      if (mounted) setState(() => _changing = false);
    }
  }

  void _reload(String instanceId) {
    if (mounted) {
      unawaited(
        ref.read(wantedProvider(widget.kind).notifier).reloadBoth(instanceId),
      );
    }
  }

  Future<void> _quick(
    LibraryItem item,
    ActiveInstance? instance,
    bool canSearch,
    bool canMonitor,
    bool busy,
  ) async {
    final choice = await showWantedQuick(
      context,
      item: item,
      canSearch: canSearch,
      canMonitor: canMonitor,
    );
    if (!mounted || instance == null) return;
    switch (choice) {
      case WantedQuickChoice.search when !busy:
        await searchWanted(context, ref, [
          (instance: instance, items: [item]),
        ], onRefresh: _reload);
      case WantedQuickChoice.monitor when !_changing:
        await _monitor([
          (instance: instance, items: [item]),
        ], !item.monitored);
      case WantedQuickChoice.select:
        _select({item.ref});
      case _:
    }
  }

  Widget _skeleton(BuildContext context, {required int rows}) {
    final width = MediaQuery.sizeOf(context).width;
    final margin = pageMargin(context);
    final shape = searchWallShape(
      available: width - 2 * margin,
      screenWidth: width,
      textScale: MediaQuery.textScalerOf(context).scale(14) / 14,
    );
    final extent = PosterCard.heightFor(
      context,
      width: shape.poster,
      reason: true,
      extraReasonLines: wantedWallReasonLines,
    );
    final grid = PosterGridSkeleton(
      columns: shape.columns,
      posterWidth: shape.poster,
      extent: extent,
      padding: EdgeInsetsDirectional.fromSTEB(
        margin,
        8,
        margin,
        8,
      ).resolve(Directionality.of(context)),
      crossSpacing: PosterCard.gap,
      mainSpacing: PosterCard.gap,
    );
    return LoadingSkeleton(
      child: SizedBox(
        height: rows * (extent + PosterCard.gap) + 16,
        child: grid,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final strings = AppLocalizations.of(context);
    final lists = ref.watch(wantedProvider(widget.kind));
    final controller = ref.read(wantedProvider(widget.kind).notifier);
    final scope = ref.watch(scopeProvider);
    final sending = ref.watch(wantedSearchesProvider);
    final layout = ref.watch(wantedLayoutProvider);
    final wall = layout == WantedLayout.wall;

    if (lists == null) {
      return Center(
        child: CircularProgressIndicator(
          semanticsLabel: UiLocalizations.of(context).loading,
        ),
      );
    }
    if (lists.isEmpty) {
      return StateMessage(
        icon: Icons.bookmark_border_outlined,
        message: strings.notOffered,
      );
    }

    final batches = <SearchBatch>[
      for (final list in lists)
        if (scope?.instance(list.instanceId) case final instance?)
          (
            instance: instance,
            items: searchable(instance, list.read?.items ?? const []),
          ),
    ];
    final offered = {
      for (final batch in batches)
        for (final item in batch.items) item.ref,
    };
    final selected = offered.isEmpty ? null : _selected?.intersection(offered);
    final chosen = <SearchBatch>[
      for (final (:instance, :items) in batches)
        if ([
              for (final item in items)
                if (selected?.contains(item.ref) ?? false) item,
            ]
            case final own when own.isNotEmpty)
          (instance: instance, items: own),
    ];
    final canSearchChosen =
        chosen.isNotEmpty &&
        chosen.every((batch) => !sending.contains(batch.instance.instance.id));

    final controls = [
      for (final batch in batches) ?wantedControls(batch.instance),
    ];
    final sortsOffered = {for (final control in controls) ...control.sorts};
    final defaults = {
      for (final control in controls) wantedDefaultOrder(control),
    };
    final query = resolveWantedQuery(
      ref.watch(wantedQueryProvider).value ?? const WantedQuery(),
      sortsOffered,
      fallback: defaults.length == 1 ? defaults.single : null,
    );
    final controlled = controls.isNotEmpty;

    final everything = <ActiveInstance>[
      for (final list in lists)
        if (scope?.instance(list.instanceId) case final instance?
            when instance.capability(CapabilityKind.command) != null &&
                list.read != null &&
                (list.read!.items.isNotEmpty || list.read!.hasMore) &&
                !sending.contains(list.instanceId))
          instance,
    ];

    final leftOut = <String>[
      for (final list in lists)
        if (scope?.instance(list.instanceId) case final instance?
            when instance.capability(CapabilityKind.command) != null &&
                list.read == null &&
                list.failure != null)
          list.name,
    ];

    final width = MediaQuery.sizeOf(context).width;
    final margin = pageMargin(context);
    final slivers = <Widget>[];
    var rows = <Widget>[];
    void flush() {
      if (rows.isEmpty) return;
      final own = rows;
      rows = <Widget>[];
      slivers.add(
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => own[index],
            childCount: own.length,
          ),
        ),
      );
    }

    if (controlled ||
        lists.any((list) => list.read?.items.isNotEmpty ?? false)) {
      rows.add(
        WantedToolbar(
          showLook: batches.any(
            (batch) =>
                batch.instance.capability(CapabilityKind.command) != null,
          ),
          count: selected?.length,
          total: switch (wantedTotalOfAll(lists)) {
            final all? when !all.saved => all.count,
            _ => null,
          },
          monitored: query.monitored,
          canMonitor: controlled,
          onMonitor: chosen.isEmpty || _changing
              ? null
              : () => unawaited(_monitor(chosen, !query.monitored)),
          canSelect: offered.isNotEmpty,
          onSelect: () => _select({}),
          onCancel: () => _select(null),
          onLook: selected != null
              ? canSearchChosen
                    ? () => unawaited(
                        searchWanted(
                          this.context,
                          ref,
                          chosen,
                          onSent: () => _select(null),
                          onRefresh: _reload,
                        ),
                      )
                    : null
              : everything.isEmpty
              ? null
              : () => unawaited(
                  searchAllWanted(
                    this.context,
                    ref,
                    everything,
                    widget.kind,
                    query: query,
                    onRefresh: _reload,
                    leftOut: leftOut,
                  ),
                ),
          layout: layout,
          onLayout: ref.read(wantedLayoutProvider.notifier).choose,
          ordering: controlled
              ? WantedOrdering(
                  query: query,
                  orders: offeredOrders(sortsOffered),
                  series: controls.every(
                    (control) =>
                        control.monitorable.contains(MediaKind.episode),
                  ),
                  creatorsOf: {
                    for (final control in controls)
                      if (control.sorts.contains(WantedSort.artist))
                        ...control.monitorable,
                  },
                  onChange: (next) => unawaited(
                    ref.read(wantedQueryProvider.notifier).change(next),
                  ),
                )
              : null,
        ),
      );
    }

    for (final list in lists) {
      final id = list.instanceId;
      final instance = scope?.instance(id);
      final busy = sending.contains(id);
      final read = list.read;
      final failure = list.failure;
      final fetchedAt = list.fetchedAt;
      final total = wantedTotalOf(list);
      final firstRead = wall && read == null && list.loading;
      rows.add(
        _ServiceHeader(
          name: list.name,
          state: switch (widget.kind) {
            WantedKind.missing => ItemState.missing,
            WantedKind.cutoffUnmet => ItemState.partial,
          },
          total: total == null || (total.count == 0 && failure == null)
              ? null
              : wantedTotalLine(strings, widget.kind, total, list),
        ),
      );
      if (busy) {
        rows.add(
          LinearProgressIndicator(
            semanticsLabel: strings.wantedSending(list.name),
          ),
        );
      }
      if (failure != null) {
        void retry() => unawaited(controller.retry(id));
        rows.add(
          read != null && fetchedAt != null
              ? StaleNotice(
                  staleness: Staleness(fetchedAt: fetchedAt, failure: failure),
                  onRetry: retry,
                )
              : _Failed(name: list.name, failure: failure, onRetry: retry),
        );
      }
      if (firstRead) rows.add(_skeleton(context, rows: 2));
      if (read != null) {
        if (read.items.isEmpty) {
          final old = failure != null;
          final next = old ? null : discoverStep(context, scope, [id]);
          rows.add(
            Padding(
              padding: EdgeInsets.all(margin),
              child: EmptyStateBody(
                icon: Icons.inbox_outlined,
                message: switch ((widget.kind, old)) {
                  (WantedKind.missing, false) => strings.wantedNoneMissing,
                  (WantedKind.cutoffUnmet, false) => strings.wantedNoneCutoff,
                  (WantedKind.missing, true) => strings.wantedEmptyStaleMissing,
                  (WantedKind.cutoffUnmet, true) =>
                    strings.wantedEmptyStaleCutoff,
                },
                actions: [?next],
              ),
            ),
          );
        }
        if (wall) {
          flush();
          if (read.items.isNotEmpty) {
            slivers.add(
              WantedWallSliver(
                items: read.items,
                sort: query.sort,
                scope: scope,
                margin: margin,
                screenWidth: width,
                available: width - 2 * margin,
                selected: selected,
                offered: offered,
                onOpen: (item) => openItem(context, ref, item.ref, item.title),
                onToggle: (item) => _toggle(item.ref),
                onQuick: (item) => unawaited(
                  _quick(
                    item,
                    instance,
                    offered.contains(item.ref),
                    canMonitor(
                      instance == null ? null : wantedControls(instance),
                      item,
                    ),
                    busy,
                  ),
                ),
              ),
            );
          }
        } else {
          for (final item in read.items) {
            rows.add(
              WantedTile(
                key: ValueKey(item.ref),
                item: item,
                kind: widget.kind,
                sort: query.sort,
                selected: selected?.contains(item.ref),
                canSearch: offered.contains(item.ref),
                canMonitor: canMonitor(
                  instance == null ? null : wantedControls(instance),
                  item,
                ),
                tracksLastSearch:
                    (instance == null ? null : wantedControls(instance))?.sorts
                        .contains(WantedSort.lastSearch) ??
                    false,
                onToggle: () => _toggle(item.ref),
                onOpen: () => openItem(context, ref, item.ref, item.title),
                onSearch: busy || instance == null
                    ? null
                    : () => unawaited(
                        searchWanted(this.context, ref, [
                          (instance: instance, items: [item]),
                        ], onRefresh: _reload),
                      ),
                onMonitor: _changing || instance == null
                    ? null
                    : () => unawaited(
                        _monitor([
                          (instance: instance, items: [item]),
                        ], !item.monitored),
                      ),
              ),
            );
          }
        }
      }
      if (list.loading && !firstRead) {
        rows.add(
          Padding(
            padding: const EdgeInsets.all(16),
            child: LinearProgressIndicator(
              semanticsLabel: strings.wantedLoading(list.name),
            ),
          ),
        );
      } else if (read != null && read.hasMore) {
        rows.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    total == null
                        ? strings.wantedShowingLoaded(read.items.length)
                        : strings.wantedShowing(read.items.length, total.count),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    onPressed: () => unawaited(controller.loadMore(id)),
                    child: Text(
                      strings.wantedShowMore,
                      semanticsLabel: total == null
                          ? strings.wantedShowMoreOf(list.name)
                          : strings.wantedShowMoreRemain(
                              list.name,
                              max(0, total.count - read.items.length),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      flush();
    }
    flush();

    return ListBack(
      active: selected != null && _shown,
      onBack: () => _select(null),
      child: RefreshIndicator(
        onRefresh: controller.reloadBoth,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            ...slivers,
            SliverToBoxAdapter(
              child: SizedBox(
                height: 16 + MediaQuery.paddingOf(context).bottom,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceHeader extends StatelessWidget {
  const _ServiceHeader({
    required this.name,
    required this.state,
    required this.total,
  });

  final String name;
  final ItemState state;
  final String? total;

  @override
  Widget build(BuildContext context) {
    final margin = pageMargin(context);
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(margin, 16, margin, 4),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeading(name),
            if (total case final total?)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: StateChip(
                  tone: state.tone(context),
                  icon: state.stateIcon,
                  text: total,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({
    required this.name,
    required this.failure,
    required this.onRetry,
  });

  final String name;
  final ServiceFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final margin = pageMargin(context);
    return AutoRetry(
      failure: failure,
      onRetry: onRetry,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: margin, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(failureMessage(context, failure)),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: onRetry,
                child: Text(
                  UiLocalizations.of(context).retry,
                  semanticsLabel: AppLocalizations.of(context)
                      .wantedRetryService(name),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
