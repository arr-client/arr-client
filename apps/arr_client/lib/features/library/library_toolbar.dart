import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'library_facts.dart';
import 'library_query.dart';

const _leastFieldWidth = 140.0;

class LibraryToolbar extends StatelessWidget {
  const LibraryToolbar({
    required this.view,
    required this.sortFields,
    required this.text,
    required this.activeFilters,
    required this.onText,
    required this.onSort,
    required this.onFilters,
    required this.onLayout,
    this.layouts = const [LibraryLayout.grid, LibraryLayout.list],
    this.onDisplay,
    this.onSelect,
    this.onLegend,
    this.onServerCommands,
    super.key,
  });

  final LibraryView view;

  final List<LibrarySortField> sortFields;

  final TextEditingController text;

  final int activeFilters;

  final ValueChanged<String> onText;
  final ValueChanged<LibrarySort> onSort;
  final VoidCallback onFilters;
  final ValueChanged<LibraryLayout> onLayout;

  final List<LibraryLayout> layouts;

  final VoidCallback? onDisplay;

  final VoidCallback? onSelect;

  final VoidCallback? onLegend;
  final VoidCallback? onServerCommands;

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
            constraints.maxWidth -
                    margin -
                    (margin - 8) -
                    4 -
                    (onServerCommands == null ? 4 : 5) * 48 <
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
                if (onServerCommands != null)
                  IconButton(
                    tooltip: strings.serverCommandsTitle,
                    onPressed: onServerCommands,
                    icon: const Icon(Icons.sync),
                  ),
                if (onSelect != null)
                  IconButton(
                    tooltip: strings.selectionStart,
                    onPressed: onSelect,
                    icon: const Icon(Icons.checklist),
                  ),
                _SortButton(
                  sort: view.sort,
                  fields: sortFields,
                  onSort: onSort,
                ),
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
                if (layouts.length > 2)
                  _LayoutButton(
                    layout: view.layout,
                    layouts: layouts,
                    onLayout: onLayout,
                    onDisplay: onDisplay,
                    onLegend: onLegend,
                  )
                else
                  IconButton(
                    tooltip: grid
                        ? strings.libraryShowList
                        : strings.libraryShowGrid,
                    onPressed: () => onLayout(
                      grid ? LibraryLayout.list : LibraryLayout.grid,
                    ),
                    icon: Icon(
                      grid
                          ? Icons.view_list_outlined
                          : Icons.grid_view_outlined,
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

extension LibraryLayoutLook on LibraryLayout {
  String label(AppLocalizations strings) => switch (this) {
    LibraryLayout.grid => strings.libraryLayoutGrid,
    LibraryLayout.list => strings.libraryLayoutList,
    LibraryLayout.overview => strings.libraryLayoutOverview,
  };

  IconData get icon => switch (this) {
    LibraryLayout.grid => Icons.grid_view_outlined,
    LibraryLayout.list => Icons.view_list_outlined,
    LibraryLayout.overview => Icons.view_agenda_outlined,
  };
}

class _LayoutButton extends StatelessWidget {
  const _LayoutButton({
    required this.layout,
    required this.layouts,
    required this.onLayout,
    required this.onDisplay,
    required this.onLegend,
  });

  final LibraryLayout layout;
  final List<LibraryLayout> layouts;
  final ValueChanged<LibraryLayout> onLayout;
  final VoidCallback? onDisplay;
  final VoidCallback? onLegend;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return PopupMenuButton<Object>(
      tooltip: strings.libraryLayout,
      icon: Icon(layout.icon),
      onSelected: (value) {
        switch (value) {
          case final LibraryLayout choice:
            onLayout(choice);
          case _Action.display:
            onDisplay?.call();
          case _Action.legend:
            onLegend?.call();
        }
      },
      itemBuilder: (context) => [
        for (final choice in layouts)
          CheckedPopupMenuItem<Object>(
            value: choice,
            checked: choice == layout,
            child: Text(choice.label(strings)),
          ),
        if (onDisplay != null) ...[
          const PopupMenuDivider(),
          PopupMenuItem<Object>(
            value: _Action.display,
            child: Text(strings.libraryDisplayOptions),
          ),
        ],
        if (onLegend != null)
          PopupMenuItem<Object>(
            value: _Action.legend,
            child: Text(strings.libraryLegend),
          ),
      ],
    );
  }
}

class _SortButton extends StatelessWidget {
  const _SortButton({
    required this.sort,
    required this.fields,
    required this.onSort,
  });

  final LibrarySort sort;
  final List<LibrarySortField> fields;
  final ValueChanged<LibrarySort> onSort;

  @override
  Widget build(BuildContext context) => PopupMenuButton<LibrarySort>(
    tooltip: AppLocalizations.of(context).librarySort,
    icon: const Icon(Icons.sort),
    onSelected: onSort,
    itemBuilder: (context) =>
        _sortEntries<LibrarySort>(AppLocalizations.of(context), sort, fields),
  );
}

List<PopupMenuEntry<T>> _sortEntries<T>(
  AppLocalizations strings,
  LibrarySort sort,
  List<LibrarySortField> fields,
) {
  final current = LibrarySortField.resolve(sort.field, fields);
  return [
    for (final field in fields)
      CheckedPopupMenuItem<T>(
        value: LibrarySort(
          field: field.name,
          ascending: field == current ? sort.ascending : field.ascendingFirst,
        ) as T,
        checked: field == current,
        child: Text(
          field == LibrarySortField.title &&
                  fields.contains(LibrarySortField.lastName)
              ? strings.librarySortFirstName
              : field.label(strings),
        ),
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

enum _Action { select, filters, layout, display, legend, commands }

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
          case _Action.display:
            toolbar.onDisplay?.call();
          case _Action.legend:
            toolbar.onLegend?.call();
          case _Action.commands:
            toolbar.onServerCommands?.call();
          case final LibraryLayout layout:
            toolbar.onLayout(layout);
          case final LibrarySort sort:
            toolbar.onSort(sort);
        }
      },
      itemBuilder: (context) => [
        if (toolbar.onServerCommands != null)
          PopupMenuItem(
            value: _Action.commands,
            child: Text(strings.serverCommandsTitle),
          ),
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
        if (toolbar.layouts.length > 2)
          for (final choice in toolbar.layouts)
            CheckedPopupMenuItem<Object>(
              value: choice,
              checked: choice == toolbar.view.layout,
              child: Text(choice.label(strings)),
            )
        else
          PopupMenuItem(
            value: _Action.layout,
            child: Text(
              grid ? strings.libraryShowList : strings.libraryShowGrid,
            ),
          ),
        if (toolbar.onDisplay != null)
          PopupMenuItem(
            value: _Action.display,
            child: Text(strings.libraryDisplayOptions),
          ),
        if (toolbar.onLegend != null)
          PopupMenuItem(
            value: _Action.legend,
            child: Text(strings.libraryLegend),
          ),
        const PopupMenuDivider(),
        PopupMenuItem(enabled: false, child: Text(strings.librarySort)),
        ..._sortEntries<Object>(strings, toolbar.view.sort, toolbar.sortFields),
      ],
    );
  }
}
