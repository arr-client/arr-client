library;

import 'dart:math';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'wanted_layout.dart';
import 'wanted_query.dart';

typedef WantedMenuOption = ({String name, bool chosen, VoidCallback choose});

class WantedOrdering {
  const WantedOrdering({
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
}

class WantedToolbar extends StatelessWidget {
  const WantedToolbar({
    required this.count,
    required this.total,
    required this.monitored,
    required this.canMonitor,
    required this.onMonitor,
    required this.canSelect,
    required this.onSelect,
    required this.onCancel,
    required this.showLook,
    required this.onLook,
    required this.layout,
    required this.onLayout,
    required this.ordering,
    super.key,
  });

  final bool showLook;

  final int? count;

  final int? total;

  final bool monitored;

  final bool canMonitor;

  final VoidCallback? onMonitor;

  final bool canSelect;

  final VoidCallback onSelect;
  final VoidCallback onCancel;

  final VoidCallback? onLook;

  final WantedLayout layout;

  final void Function(WantedLayout layout) onLayout;

  final WantedOrdering? ordering;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final margin = pageMargin(context);
    final count = this.count;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(margin, 8, margin, 0),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            if (count != null) ...[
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
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                onPressed: onCancel,
                child: Text(UiLocalizations.of(context).cancel),
              ),
              if (canMonitor)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  onPressed: onMonitor,
                  child: Text(
                    monitored
                        ? strings.wantedUnmonitorSelected
                        : strings.wantedMonitorSelected,
                  ),
                ),
            ],
            if (showLook)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                icon: const Icon(Icons.search),
                label: Text(
                  strings.wantedSearchAll,
                  semanticsLabel: count == null
                      ? strings.wantedLookForList
                      : strings.wantedLookForSelected(count),
                ),
                onPressed: onLook,
              ),
            IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.more_vert),
              tooltip: strings.wantedMoreOptions,
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                showDragHandle: true,
                builder: (sheet) => _Options(
                  canSelect: canSelect && count == null,
                  onSelect: onSelect,
                  layout: layout,
                  onLayout: onLayout,
                  ordering: ordering,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Options extends StatelessWidget {
  const _Options({
    required this.canSelect,
    required this.onSelect,
    required this.layout,
    required this.onLayout,
    required this.ordering,
  });

  final bool canSelect;
  final VoidCallback onSelect;
  final WantedLayout layout;
  final void Function(WantedLayout layout) onLayout;
  final WantedOrdering? ordering;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final margin = pageMargin(context);
    final ordering = this.ordering;
    final wall = layout == WantedLayout.wall;
    final query = ordering?.query;
    String order(WantedSort sort, bool ascending) => wantedOrderName(
      strings,
      sort,
      ascending,
      series: ordering!.series,
      creatorsOf: ordering.creatorsOf,
    );
    final shown = query == null || query.monitored
        ? strings.wantedFilterMonitored
        : strings.wantedFilterUnmonitored;
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (canSelect)
              _Entry(
                icon: Icons.check_circle_outline,
                name: strings.wantedSelect,
                chosen: false,
                onTap: onSelect,
              ),
            _Entry(
              icon: wall ? Icons.view_list : Icons.grid_view,
              name: wall ? strings.wantedLayoutList : strings.wantedLayoutWall,
              chosen: false,
              onTap: () =>
                  onLayout(wall ? WantedLayout.list : WantedLayout.wall),
            ),
            if (ordering != null && query != null) ...[
              _Heading(
                text: strings.wantedSortButton(
                  order(query.sort, query.ascending),
                ),
                margin: margin,
              ),
              for (final (sort, ascending) in ordering.orders)
                _Entry(
                  name: order(sort, ascending),
                  chosen: sort == query.sort && ascending == query.ascending,
                  onTap: () => ordering.onChange(
                    query.copyWith(sort: sort, ascending: ascending),
                  ),
                ),
              _Heading(text: strings.wantedFilterButton(shown), margin: margin),
              for (final monitored in [true, false])
                _Entry(
                  name: monitored
                      ? strings.wantedFilterMonitored
                      : strings.wantedFilterUnmonitored,
                  chosen: monitored == query.monitored,
                  onTap: () =>
                      ordering.onChange(query.copyWith(monitored: monitored)),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.text, required this.margin});

  final String text;
  final double margin;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.fromSTEB(margin, 16, margin, 4),
    child: SectionHeading(text),
  );
}

class _Entry extends StatelessWidget {
  const _Entry({
    required this.name,
    required this.chosen,
    required this.onTap,
    this.icon,
  });

  final String name;
  final bool chosen;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final ink = Theme.of(context).colorScheme.onSurface;
    return ListTile(
      minTileHeight: 48,
      leading: icon == null ? null : Icon(icon, color: ink),
      title: Text(
        name,
        semanticsLabel: chosen ? '$name, ${strings.wantedChosen}' : name,
      ),
      trailing: chosen ? Icon(Icons.check, color: ink) : null,
      onTap: () {
        Navigator.pop(context);
        onTap();
      },
    );
  }
}
