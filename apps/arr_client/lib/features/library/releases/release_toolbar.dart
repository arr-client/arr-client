import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import 'release_view.dart';

class ReleaseToolbar extends StatelessWidget {
  const ReleaseToolbar({
    required this.view,
    required this.text,
    required this.onChanged,
    required this.onFilters,
    this.extended = false,
    super.key,
  });

  final ReleaseView view;

  final TextEditingController text;

  final ValueChanged<ReleaseView> onChanged;
  final VoidCallback onFilters;

  final bool extended;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final filters = view.activeFilters;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: text,
            onChanged: (value) => onChanged(view.copyWith(text: value)),
            textInputAction: TextInputAction.search,
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            decoration: InputDecoration(
              hintText: strings.releasesFilterHint,
              isDense: true,
              border: const OutlineInputBorder(),
              suffixIcon: view.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: strings.libraryClearText,
                      onPressed: () {
                        text.clear();
                        onChanged(view.copyWith(text: ''));
                      },
                    ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        ReleaseSortButton(
          choices: [
            ReleaseSort.server,
            ReleaseSort.score,
            ReleaseSort.seeders,
            ReleaseSort.size,
            ReleaseSort.age,
            ReleaseSort.title,
            if (extended) ...[
              ReleaseSort.quality,
              ReleaseSort.rejections,
              ReleaseSort.indexer,
            ],
          ],
          sort: view.sort,
          ascending: view.ascending,
          onChanged: (sort, ascending) =>
              onChanged(view.copyWith(sort: sort, ascending: ascending)),
        ),
        IconButton(
          tooltip: filters == 0
              ? strings.libraryFilters
              : strings.libraryFiltersOn(filters),
          onPressed: onFilters,
          icon: CountBadge(
            count: filters,
            child: const Icon(Icons.filter_list),
          ),
        ),
      ],
    );
  }
}
