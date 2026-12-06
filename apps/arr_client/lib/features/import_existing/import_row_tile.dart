library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'import_row_view.dart';
import 'import_state.dart';

const importPosterSize = Size(60, 90);

class ImportRowTile extends StatelessWidget {
  const ImportRowTile({
    required this.row,
    required this.kind,
    required this.duplicate,
    required this.busy,
    required this.artwork,
    required this.onSelected,
    required this.onChange,
    required this.onRetryLookup,
    super.key,
  });

  final ImportRow row;
  final MediaKind kind;
  final bool duplicate;
  final bool busy;
  final ArtworkLoader? artwork;
  final ValueChanged<bool> onSelected;
  final VoidCallback onChange;
  final VoidCallback onRetryLookup;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final facts = rowFacts(context, row, kind, duplicate: duplicate);
    final chosen = row.chosen;
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final sentence = [
      row.folder.name,
      facts.word,
      ?(chosen == null ? null : titleLine(chosen)),
      ?facts.detail,
    ].join('. ');
    final canChange =
        row.settled && !busy && !row.added && !row.adding && !row.unlisted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox.square(
                    dimension: 48,
                    child: Checkbox(
                      value: row.selected && !duplicate,
                      semanticLabel: strings.seriesImportSelectFolder(
                        row.folder.name,
                      ),
                      onChanged: row.canSelect && !busy
                          ? (value) => onSelected(value ?? false)
                          : null,
                    ),
                  ),
                  ExcludeSemantics(
                    child: SizedBox.fromSize(
                      size: importPosterSize,
                      child: chosen == null
                          ? DecoratedBox(
                              decoration: BoxDecoration(
                                color:
                                    theme.colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.folder_outlined,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            )
                          : ArtworkPoster(
                              kind: kind,
                              images: chosen.images,
                              artwork: artwork,
                              width: importPosterSize.width,
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      container: true,
                      label: sentence,
                      excludeSemantics: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(row.folder.name, style: quiet),
                          if (chosen != null)
                            Text(
                              titleLine(chosen),
                              style: theme.textTheme.titleMedium,
                            ),
                          const SizedBox(height: 4),
                          StateLabel(facts: facts),
                          if (facts.detail case final detail?) ...[
                            const SizedBox(height: 4),
                            Text(detail, style: quiet),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (canChange)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    children: [
                      if (row.lookup is LookupFailed ||
                          row.lookup is LookupStopped)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          icon: const Icon(Icons.refresh),
                          label: Semantics(
                            label: strings.seriesImportTryAgainFor(
                              row.folder.name,
                            ),
                            excludeSemantics: true,
                            child: Text(strings.seriesImportTryAgain),
                          ),
                          onPressed: onRetryLookup,
                        ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        icon: const Icon(Icons.swap_horiz),
                        label: Semantics(
                          label: strings.seriesImportChangeMatchFor(
                            row.folder.name,
                          ),
                          excludeSemantics: true,
                          child: Text(strings.seriesImportChangeMatch),
                        ),
                        onPressed: onChange,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
