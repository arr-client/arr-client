import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import 'release_sort.dart';

class ReleaseSortButton extends StatelessWidget {
  const ReleaseSortButton({
    required this.choices,
    required this.sort,
    required this.ascending,
    required this.onChanged,
    super.key,
  });

  final List<ReleaseSort> choices;

  final ReleaseSort sort;

  final bool ascending;

  final void Function(ReleaseSort sort, bool ascending) onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = UiLocalizations.of(context);
    return PopupMenuButton<(ReleaseSort, bool)>(
      tooltip: strings.releaseSortTooltip,
      icon: const Icon(Icons.sort),
      onSelected: (choice) => onChanged(choice.$1, choice.$2),
      itemBuilder: (context) => [
        for (final choice in choices)
          CheckedPopupMenuItem(
            value: (choice, choice == sort ? ascending : choice.ascendingFirst),
            checked: choice == sort,
            child: Text(switch (choice) {
              ReleaseSort.server => strings.releaseSortServer,
              ReleaseSort.score => strings.releaseSortScore,
              ReleaseSort.seeders => strings.releaseSortSeeders,
              ReleaseSort.size => strings.releaseSortSize,
              ReleaseSort.age => strings.releaseSortAge,
              ReleaseSort.title => strings.releaseSortTitle,
              ReleaseSort.indexer => strings.releaseSortIndexer,
              ReleaseSort.quality => strings.releaseSortQuality,
              ReleaseSort.rejections => strings.releaseSortRejections,
            }),
          ),
        if (sort != ReleaseSort.server) ...[
          const PopupMenuDivider(),
          for (final direction in const [true, false])
            CheckedPopupMenuItem(
              value: (sort, direction),
              checked: ascending == direction,
              child: Text(
                direction
                    ? strings.releaseSortAscending
                    : strings.releaseSortDescending,
              ),
            ),
        ],
      ],
    );
  }
}
