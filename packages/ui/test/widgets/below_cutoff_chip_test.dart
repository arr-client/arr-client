import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'app.dart';

void main() {
  testWidgets('says Below cutoff with the upgrade icon in the orange tone, '
      'as one item', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(testApp(const BelowCutoffChip()));

    final chip = tester.widget<StateChip>(find.byType(StateChip));
    expect(chip.text, 'Below cutoff');
    expect(chip.icon, belowCutoffIcon);
    expect(chip.icon, Icons.arrow_circle_up);
    expect(chip.tone, ItemStateColors.light.needsAttention);
    expect(chip.tone, isNot(ItemStateColors.light.downloaded));
    expect(find.bySemanticsLabel('Below cutoff'), findsOneWidget);
    semantics.dispose();
  });
}
