import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';

class SelectionBar extends StatelessWidget {
  const SelectionBar({
    required this.count,
    required this.onCancel,
    this.instanceName,
    this.note,
    this.onEdit,
    this.onSearch,
    this.onMonitoring,
    this.onRename,
    this.onDelete,
    this.showSearch = true,
    this.showBulk = false,
    super.key,
  });

  final int count;

  final String? instanceName;

  final String? note;

  final VoidCallback onCancel;

  final VoidCallback? onEdit;
  final VoidCallback? onSearch;
  final VoidCallback? onMonitoring;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;

  final bool showSearch;

  final bool showBulk;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => Padding(
        padding: EdgeInsets.symmetric(
          horizontal: screenMargin(constraints.maxWidth),
          vertical: 4,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: strings.selectionCancel,
                  onPressed: onCancel,
                ),
                Semantics(
                  liveRegion: true,
                  child: Text(switch (instanceName) {
                    final name? => strings.selectionCountOn(count, name),
                    null => strings.selectionCount(count),
                  }),
                ),
                if (showSearch)
                  TextButton(
                    onPressed: onSearch,
                    child: Text(strings.selectionSearch),
                  ),
                FilledButton.tonal(
                  onPressed: onEdit,
                  child: Text(strings.selectionEdit),
                ),
                if (showBulk) ...[
                  TextButton(
                    onPressed: onMonitoring,
                    child: Text(strings.selectionMonitoring),
                  ),
                  TextButton(
                    onPressed: onRename,
                    child: Text(strings.selectionRename),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    icon: const Icon(Icons.delete_outline),
                    onPressed: onDelete,
                    label: Text(strings.selectionDelete),
                  ),
                ],
              ],
            ),
            if (note case final note?) Text(note),
          ],
        ),
      ),
    );
  }
}
