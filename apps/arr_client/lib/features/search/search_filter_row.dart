library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'search_hit.dart';
import 'search_standing.dart';

class SearchFilterRow extends StatelessWidget {
  const SearchFilterRow({
    required this.hits,
    required this.selected,
    required this.onSelected,
    required this.margin,
    super.key,
  });

  final List<SearchHit> hits;

  final SearchFilter selected;

  final ValueChanged<SearchFilter> onSelected;

  final double margin;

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
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: margin),
        child: Row(
          spacing: 8,
          children: [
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
      ),
    );
  }
}
