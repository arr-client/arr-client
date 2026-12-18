import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import 'item_state_lines.dart';

class UpgradeLine extends StatelessWidget {
  const UpgradeLine({
    required this.below,
    required this.title,
    required this.onSearch,
    this.total,
    super.key,
  });

  final int below;

  final int? total;

  final String title;

  final VoidCallback? onSearch;

  @override
  Widget build(BuildContext context) {
    if (below <= 0) return const SizedBox.shrink();
    final strings = UiLocalizations.of(context);
    final tone = ItemState.needsAttention.tone(context);
    final of = total;
    final text = of == null
        ? strings.upgradeBelowCount(below)
        : strings.upgradeBelowOfTotal(below, of);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        MergeSemantics(
          child: StateChip(tone: tone, icon: Icons.arrow_circle_up, text: text),
        ),
        Semantics(
          button: true,
          enabled: onSearch != null,
          label: strings.upgradeSearchOf(title),
          excludeSemantics: true,
          onTap: onSearch,
          child: TextButton.icon(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            icon: const Icon(Icons.search),
            label: Text(strings.upgradeSearch),
            onPressed: onSearch,
          ),
        ),
      ],
    );
  }
}
