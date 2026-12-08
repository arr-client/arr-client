import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';

const collapsedChoiceCount = 12;

const searchableChoiceCount = 30;

typedef FilterChoice = ({
  Object id,
  String name,
  String label,
  IconData? icon,
  bool selected,
  ValueChanged<bool> onSelected,
});

class FilterChoices extends StatefulWidget {
  const FilterChoices({required this.title, required this.choices, super.key});

  final String title;

  final List<FilterChoice> choices;

  @override
  State<FilterChoices> createState() => _FilterChoicesState();
}

class _FilterChoicesState extends State<FilterChoices> {
  final _search = TextEditingController();

  var _expanded = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    if (_expanded) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scrollable.ensureVisible(context, alignment: 0.3);
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final searchable = widget.choices.length > searchableChoiceCount;
    final query = searchable ? _search.text.trim().toLowerCase() : '';
    bool matches(FilterChoice choice) =>
        choice.name.toLowerCase().contains(query);
    final found = widget.choices.where(matches).length;
    var room = _expanded ? found : collapsedChoiceCount;
    final shown = <FilterChoice>[];
    for (final choice in widget.choices) {
      final within = matches(choice) && room > 0;
      if (within) room--;
      if (within || choice.selected) shown.add(choice);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (searchable)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                label: Text(
                  strings.librarySearchChoices,
                  semanticsLabel: strings.librarySearchChoicesOf(widget.title),
                ),
                prefixIcon: const ExcludeSemantics(child: Icon(Icons.search)),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: strings.libraryClearSearchChoicesOf(
                          widget.title,
                        ),
                        onPressed: () => setState(_search.clear),
                      ),
              ),
            ),
          ),
        Wrap(
          spacing: 8,
          children: [
            for (final choice in shown)
              WrappingChip.filter(
                key: ValueKey(choice.id),
                avatar: switch (choice.icon) {
                  final icon? => ExcludeSemantics(child: Icon(icon)),
                  null => null,
                },
                label: choice.label,
                selected: choice.selected,
                onSelected: choice.onSelected,
              ),
          ],
        ),
        if (found == 0) Text(strings.libraryNoChoiceMatches),
        if (found > collapsedChoiceCount)
          TextButton.icon(
            icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
            label: Text(
              _expanded
                  ? strings.libraryShowFewerChoices
                  : strings.libraryShowAllChoices(found),
              semanticsLabel: _expanded
                  ? strings.libraryShowFewerChoicesOf(widget.title)
                  : strings.libraryShowAllChoicesOf(found, widget.title),
            ),
            onPressed: _toggle,
          ),
      ],
    );
  }
}
