library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'search_chip_scroll.dart';

typedef SearchKindChoice = ({
  Object id,
  String label,
  bool selected,
  VoidCallback onSelected,
});

class SearchKindRow extends StatelessWidget {
  const SearchKindRow({required this.choices, super.key});

  final List<SearchKindChoice> choices;

  @override
  Widget build(BuildContext context) {
    if (choices.length < 2) return const SizedBox.shrink();
    final margin = pageMargin(context);
    return LayoutBuilder(
      builder: (context, constraints) => SearchChipScroll(
        margin: margin,
        children: [
          for (final choice in choices)
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: (constraints.maxWidth - 2 * margin) * 1.25,
              ),
              child: WrappingChip.choice(
                key: ValueKey(choice.id),
                label: choice.label,
                selected: choice.selected,
                onSelected: (_) => choice.onSelected(),
              ),
            ),
        ],
      ),
    );
  }
}
