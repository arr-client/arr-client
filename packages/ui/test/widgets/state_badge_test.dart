import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import 'app.dart';

void main() {
  test('only the states that colour and icon leave ambiguous need a word', () {
    expect(
      {
        for (final state in ItemState.values)
          if (state.needsWord) state,
      },
      {
        ItemState.needsAttention,
        ItemState.partial,
        ItemState.unmonitored,
        ItemState.unreleased,
      },
    );
  });

  testWidgets('is read as the state word and has it as its tooltip', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      testApp(
        Builder(
          builder: (context) => StateBadge.item(context, ItemState.downloaded),
        ),
      ),
    );

    expect(find.bySemanticsLabel('Downloaded'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.text('Downloaded'), findsNothing);
    final tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
    expect(tooltip.message, 'Downloaded');
    semantics.dispose();
  });

  testWidgets('can leave the reading to the row it sits in', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      testApp(
        Builder(
          builder: (context) =>
              StateBadge.item(context, ItemState.missing, announce: false),
        ),
      ),
    );

    expect(find.bySemanticsLabel('Missing'), findsNothing);
    semantics.dispose();
  });

  testWidgets('is accessible for every state in both themes', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      testApp(
        Builder(
          builder: (context) => Wrap(
            children: [
              for (final state in ItemState.values)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: StateThumbnail(
                    thumbnail: const SizedBox(width: 72, height: 40),
                    badge: StateBadge.item(context, state),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    await expectAccessible(tester);
    semantics.dispose();
  });
}
