import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import '../theme/item_state_colors.dart';
import 'item_state_lines.dart';

const belowCutoffIcon = Icons.arrow_circle_up;

extension BelowCutoffLook on BuildContext {
  StateTone get belowCutoffTone => ItemState.needsAttention.tone(this);
}

class BelowCutoffChip extends StatelessWidget {
  const BelowCutoffChip({super.key});

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: StateChip(
      tone: context.belowCutoffTone,
      icon: belowCutoffIcon,
      text: UiLocalizations.of(context).belowCutoff,
    ),
  );
}
