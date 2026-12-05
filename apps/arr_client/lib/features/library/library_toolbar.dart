import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'library_query.dart';

const _leastFieldWidth = 140.0;

class LibraryToolbar extends StatelessWidget {
  const LibraryToolbar({
    required this.view,
    required this.text,
    required this.activeFilters,
    required this.onText,
    required this.onSort,
    required this.onFilters,
    required this.onLayout,
    this.onSelect,
    super.key,
  });

  final LibraryView view;

  final TextEditingController text;

  final int activeFilters;

  final ValueChanged<String> onText;
  final ValueChanged<LibrarySort> onSort;
  final VoidCallback onFilters;
  final ValueChanged<LibraryLayout> onLayout;

  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final grid = view.layout == LibraryLayout.grid;
    final beside = ListDetail.of(context)?.isSplit ?? false;
    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
        final compact =
            beside &&
            constraints.maxWidth - margin - (margin - 8) - 4 - 4 * 48 <
                _leastFieldWidth;
        return Padding(
          padding: EdgeInsets.fromLTRB(margin, 8, margin - 8, 4),
          child: Row(
            children: [
              Expanded(
                child: ValueListenableBuilder(
                  valueListenable: text,
                  builder: (context, value, _) => TextField(
                    controller: text,
                    onChanged: onText,
                    textInputAction: TextInputAction.search,
                    onTapOutside: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    decoration: InputDecoration(
                      hintText: strings.libraryFilterHint,
                      isDense: true,
                      border: const OutlineInputBorder(),
                      suffixIcon: value.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close),
                              tooltip: strings.libraryClearText,
                              onPressed: () {
                                text.clear();
                                onText('');
                              },
                            ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              if (compact)
                _MenuButton(toolbar: this)
              else ...[
                if (onSelect != null)
                  IconButton(
                    tooltip: strings.selectionStart,
                    onPressed: onSelect,
                    icon: const Icon(Icons.checklist),
                  ),
                _SortButton(sort: view.sort, onSort: onSort),
                IconButton(
                  tooltip: activeFilters == 0
                      ? strings.libraryFilters
                      : strings.libraryFiltersOn(activeFilters),
                  onPressed: onFilters,
                  icon: CountBadge(
                    count: activeFilters,
                    child: const Icon(Icons.filter_list),
                  ),
                ),
                IconButton(
                  tooltip: grid
                      ? strings.libraryShowList
                      : strings.libraryShowGrid,
                  onPressed: () =>
                      onLayout(grid ? LibraryLayout.list : LibraryLayout.grid),
                  icon: Icon(
                    grid ? Icons.view_list_outlined : Icons.grid_view_outlined,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _SortButton extends StatelessWidget {
  const _SortButton({required this.sort, required this.onSort});

  final LibrarySort sort;
  final ValueChanged<LibrarySort> onSort;

  @override
  Widget build(BuildContext context) => PopupMenuButton<LibrarySort>(
    tooltip: AppLocalizations.of(context).librarySort,
    icon: const Icon(Icons.sort),
    onSelected: onSort,
    itemBuilder: (context) =>
        _sortEntries<LibrarySort>(AppLocalizations.of(context), sort),
  );
}

List<PopupMenuEntry<T>> _sortEntries<T>(
  AppLocalizations strings,
  LibrarySort sort,
) {
  final current = LibrarySortField.of(sort.field);
  return [
    for (final field in LibrarySortField.values)
      CheckedPopupMenuItem<T>(
        value: LibrarySort(
          field: field.name,
          ascending: field == current ? sort.ascending : field.ascendingFirst,
        ) as T,
        checked: field == current,
        child: Text(switch (field) {
          LibrarySortField.title => strings.librarySortTitle,
          LibrarySortField.added => strings.librarySortAdded,
          LibrarySortField.year => strings.librarySortYear,
          LibrarySortField.size => strings.librarySortSize,
        }),
      ),
    const PopupMenuDivider(),
    for (final ascending in const [true, false])
      CheckedPopupMenuItem<T>(
        value: LibrarySort(field: current.name, ascending: ascending) as T,
        checked: sort.ascending == ascending,
        child: Text(
          ascending
              ? strings.librarySortAscending
              : strings.librarySortDescending,
        ),
      ),
  ];
}

enum _Action { select, filters, layout }

class _MenuButton extends StatelessWidget {
  const _MenuButton({required this.toolbar});

  final LibraryToolbar toolbar;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final grid = toolbar.view.layout == LibraryLayout.grid;
    final filters = toolbar.activeFilters;
    return PopupMenuButton<Object>(
      tooltip: strings.libraryViewOptions,
      icon: CountBadge(count: filters, child: const Icon(Icons.more_vert)),
      onSelected: (value) {
        switch (value) {
          case _Action.select:
            toolbar.onSelect?.call();
          case _Action.filters:
            toolbar.onFilters();
          case _Action.layout:
            toolbar.onLayout(grid ? LibraryLayout.list : LibraryLayout.grid);
          case final LibrarySort sort:
            toolbar.onSort(sort);
        }
      },
      itemBuilder: (context) => [
        if (toolbar.onSelect != null)
          PopupMenuItem(
            value: _Action.select,
            child: Text(strings.selectionStart),
          ),
        PopupMenuItem(
          value: _Action.filters,
          child: Text(
            filters == 0
                ? strings.libraryFilters
                : strings.libraryFiltersOn(filters),
          ),
        ),
        PopupMenuItem(
          value: _Action.layout,
          child: Text(grid ? strings.libraryShowList : strings.libraryShowGrid),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(enabled: false, child: Text(strings.librarySort)),
        ..._sortEntries<Object>(strings, toolbar.view.sort),
      ],
    );
  }
}
