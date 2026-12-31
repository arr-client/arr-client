library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'search_chip_scroll.dart';
import 'search_hit.dart';
import 'search_sort.dart';
import 'search_standing.dart';

class SearchFilterRow extends StatelessWidget {
  const SearchFilterRow({
    required this.hits,
    required this.selected,
    required this.onSelected,
    required this.margin,
    this.sort = SearchSort.bestMatch,
    this.onSort,
    super.key,
  });

  final List<SearchHit> hits;

  final SearchFilter selected;

  final ValueChanged<SearchFilter> onSelected;

  final double margin;

  final SearchSort sort;

  final ValueChanged<SearchSort>? onSort;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    String label(SearchFilter filter) {
      final count = filteredHits(hits, filter).length;
      return switch (filter) {
        SearchFilter.all => strings.searchFilterAll(count),
        SearchFilter.notInLibrary => strings.searchFilterNotHeld(count),
        SearchFilter.inLibrary => strings.searchFilterHeld(count),
      };
    }

    return LayoutBuilder(
      builder: (context, constraints) => SearchChipScroll(
        margin: margin,
        children: [
          if (onSort case final onSort?) _SortMenu(sort: sort, onSort: onSort),
          for (final filter in SearchFilter.values)
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: (constraints.maxWidth - 2 * margin) * 1.25,
              ),
              child: WrappingChip.choice(
                label: label(filter),
                selected: selected == filter,
                onSelected: (_) => onSelected(filter),
              ),
            ),
        ],
      ),
    );
  }
}

class _SortMenu extends StatelessWidget {
  const _SortMenu({required this.sort, required this.onSort});

  final SearchSort sort;

  final ValueChanged<SearchSort> onSort;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    String name(SearchSort sort) => switch (sort) {
      SearchSort.bestMatch => strings.searchSortBestMatch,
      SearchSort.newest => strings.searchSortNewest,
      SearchSort.highestRated => strings.searchSortHighestRated,
    };
    final button = strings.searchSortButton(name(sort));
    return MenuAnchor(
      menuChildren: [
        for (final option in SearchSort.values)
          MenuItemButton(
            leadingIcon: Icon(option == sort ? Icons.check : null),
            onPressed: () => onSort(option),
            child: Text(
              name(option),
              semanticsLabel: option == sort
                  ? '${name(option)}, ${strings.searchSortChosen}'
                  : name(option),
            ),
          ),
      ],
      builder: (context, menu, _) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
        icon: const Icon(Icons.sort),
        label: Text(button),
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}
