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
import 'wanted_controller.dart';
import 'wanted_monitor.dart';
import 'wanted_query.dart';
import 'wanted_search.dart';
import 'wanted_tile.dart';
import 'wanted_totals.dart';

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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final strings = AppLocalizations.of(context);
    final lists = ref.watch(wantedProvider(widget.kind));
    final controller = ref.read(wantedProvider(widget.kind).notifier);
    final scope = ref.watch(scopeProvider);
    final sending = ref.watch(wantedSearchesProvider);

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

    final rows = <Widget>[
      if (controlled)
        _Controls(
          query: query,
          orders: offeredOrders(sortsOffered),
          series: controls.every(
            (control) => control.monitorable.contains(MediaKind.episode),
          ),
          creatorsOf: {
            for (final control in controls)
              if (control.sorts.contains(WantedSort.artist))
                ...control.monitorable,
          },
          onChange: (next) =>
              unawaited(ref.read(wantedQueryProvider.notifier).change(next)),
        ),
      if (offered.isNotEmpty)
        _SelectionBar(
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
          onSelect: () => _select({}),
          onCancel: () => _select(null),
          onSearch: canSearchChosen
              ? () => unawaited(
                  searchWanted(
                    this.context,
                    ref,
                    chosen,
                    onSent: () => _select(null),
                    onRefresh: _reload,
                  ),
                )
              : null,
        ),
    ];

    for (final list in lists) {
      final id = list.instanceId;
      final instance = scope?.instance(id);
      final busy = sending.contains(id);
      final read = list.read;
      final failure = list.failure;
      final fetchedAt = list.fetchedAt;
      final total = wantedTotalOf(list);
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
          showSearchAll:
              selected == null &&
              instance?.capability(CapabilityKind.command) != null &&
              read != null &&
              (read.items.isNotEmpty || read.hasMore),
          onSearchAll: busy || instance == null
              ? null
              : () => unawaited(
                  searchAllWanted(
                    this.context,
                    ref,
                    instance,
                    widget.kind,
                    query: query,
                    onRefresh: _reload,
                  ),
                ),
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
      if (read != null) {
        if (read.items.isEmpty) {
          final old = failure != null;
          final next = old ? null : discoverStep(context, scope, [id]);
          rows.add(
            Padding(
              padding: EdgeInsets.all(
                screenMargin(MediaQuery.sizeOf(context).width),
              ),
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
      if (list.loading) {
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
    }

    return ListBack(
      active: selected != null && _shown,
      onBack: () => _select(null),
      child: RefreshIndicator(
        onRefresh: controller.reloadBoth,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(
            bottom: 16 + MediaQuery.paddingOf(context).bottom,
          ),
          itemCount: rows.length,
          itemBuilder: (context, index) => rows[index],
        ),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.query,
    required this.orders,
    required this.series,
    required this.creatorsOf,
    required this.onChange,
  });

  final WantedQuery query;
  final List<(WantedSort, bool)> orders;
  final bool series;
  final Set<MediaKind> creatorsOf;
  final void Function(WantedQuery query) onChange;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    final order = wantedOrderName(
      strings,
      query.sort,
      query.ascending,
      series: series,
      creatorsOf: creatorsOf,
    );
    final shown = query.monitored
        ? strings.wantedFilterMonitored
        : strings.wantedFilterUnmonitored;
    return Padding(
      padding: EdgeInsets.fromLTRB(margin, 8, margin, 0),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            _Choice(
              icon: Icons.sort,
              label: strings.wantedSortButton(order),
              hint: strings.wantedSortMenu,
              options: [
                for (final (sort, ascending) in orders)
                  (
                    name: wantedOrderName(
                      strings,
                      sort,
                      ascending,
                      series: series,
                      creatorsOf: creatorsOf,
                    ),
                    chosen: sort == query.sort && ascending == query.ascending,
                    choose: () => onChange(
                      query.copyWith(sort: sort, ascending: ascending),
                    ),
                  ),
              ],
            ),
            _Choice(
              icon: Icons.filter_list,
              label: strings.wantedFilterButton(shown),
              hint: strings.wantedFilterMenu,
              options: [
                for (final monitored in [true, false])
                  (
                    name: monitored
                        ? strings.wantedFilterMonitored
                        : strings.wantedFilterUnmonitored,
                    chosen: monitored == query.monitored,
                    choose: () =>
                        onChange(query.copyWith(monitored: monitored)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.label,
    required this.hint,
    required this.options,
  });

  final IconData icon;
  final String label;

  final String hint;

  final List<({String name, bool chosen, VoidCallback choose})> options;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return MenuAnchor(
      menuChildren: [
        for (final option in options)
          MenuItemButton(
            leadingIcon: Icon(option.chosen ? Icons.check : null),
            onPressed: option.choose,
            child: Text(
              option.name,
              semanticsLabel: option.chosen
                  ? '${option.name}, ${strings.wantedChosen}'
                  : option.name,
            ),
          ),
      ],
      builder: (context, controller, _) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
        icon: Icon(icon),
        label: Text(label, semanticsLabel: '$hint: $label'),
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}

class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.count,
    required this.total,
    required this.monitored,
    required this.canMonitor,
    required this.onMonitor,
    required this.onSelect,
    required this.onCancel,
    required this.onSearch,
  });

  final int? count;

  final int? total;

  final bool monitored;

  final bool canMonitor;

  final VoidCallback? onMonitor;

  final VoidCallback onSelect;
  final VoidCallback onCancel;

  final VoidCallback? onSearch;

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
                TextButton(
                  onPressed: onSelect,
                  child: Text(strings.wantedSelect),
                ),
              ]
            : [
                Semantics(
                  liveRegion: true,
                  child: Text(switch (total) {
                    final total? => strings.wantedSelectedOf(
                      count,
                      max(total, count),
                    ),
                    null => strings.wantedSelectedCount(count),
                  }),
                ),
                TextButton(
                  onPressed: onCancel,
                  child: Text(UiLocalizations.of(context).cancel),
                ),
                if (canMonitor)
                  OutlinedButton(
                    onPressed: onMonitor,
                    child: Text(
                      monitored
                          ? strings.wantedUnmonitorSelected
                          : strings.wantedMonitorSelected,
                    ),
                  ),
                FilledButton.tonal(
                  onPressed: onSearch,
                  child: Text(strings.wantedSearchSelected),
                ),
              ],
      ),
    );
  }
}

class _ServiceHeader extends StatelessWidget {
  const _ServiceHeader({
    required this.name,
    required this.state,
    required this.total,
    required this.showSearchAll,
    required this.onSearchAll,
  });

  final String name;
  final ItemState state;
  final String? total;
  final bool showSearchAll;
  final VoidCallback? onSearchAll;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    return Padding(
      padding: EdgeInsets.fromLTRB(margin, 16, margin, 4),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (showSearchAll)
                  OutlinedButton(
                    onPressed: onSearchAll,
                    child: Text(
                      strings.wantedSearchAll,
                      semanticsLabel: strings.wantedSearchAllOf(name),
                    ),
                  ),
              ],
            ),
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
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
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
