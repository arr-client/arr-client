import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import '../theme/item_state_colors.dart';
import 'item_state_lines.dart';

class NewItemsFact extends StatelessWidget {
  const NewItemsFact({
    required this.name,
    required this.value,
    required this.allWord,
    required this.noneWord,
    required this.newerWord,
    required this.explanation,
    required this.editLabel,
    required this.onEdit,
    super.key,
  });

  final String name;

  final MonitorNewItems value;

  final String allWord;

  final String noneWord;

  final String newerWord;

  final String explanation;

  final String editLabel;

  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final strings = UiLocalizations.of(context);
    final theme = Theme.of(context);
    final word = switch (value) {
      MonitorNewItems.all => allWord,
      MonitorNewItems.none => noneWord,
      MonitorNewItems.newOnes => newerWord,
      MonitorNewItems.unknown => strings.factNotRead,
    };
    final warns = value == MonitorNewItems.none;
    final label = warns
        ? '$name: $word, ${strings.factWarning}. $explanation'
        : '$name: $word';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            container: true,
            label: label,
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (warns) ...[
                    const SizedBox(height: 2),
                    StateChip(
                      tone: ItemState.needsAttention.tone(context),
                      icon: ItemState.needsAttention.stateIcon,
                      text: word,
                    ),
                    const SizedBox(height: 4),
                    Text(explanation),
                  ] else
                    Text(word),
                ],
              ),
            ),
          ),
          if (warns)
            TextButton(
              onPressed: onEdit,
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              child: Text(editLabel),
            ),
        ],
      ),
    );
  }
}
