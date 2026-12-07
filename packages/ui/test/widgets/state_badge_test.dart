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

  testWidgets('shows the word on a long press', (tester) async {
    await tester.pumpWidget(
      testApp(
        Center(
          child: Builder(
            builder: (context) =>
                StateBadge.item(context, ItemState.downloaded),
          ),
        ),
      ),
    );

    expect(find.text('Downloaded'), findsNothing);
    await tester.longPress(find.byType(StateBadge));
    await tester.pumpAndSettle();
    expect(find.text('Downloaded'), findsOneWidget);
  });

  test('every state has its own icon shape', () {
    final icons = {for (final state in ItemState.values) state.stateIcon};
    expect(icons.length, ItemState.values.length);
  });

  testWidgets('the icon holds 3:1 on its badge in every theme', (tester) async {
    double luminance(Color c) => c.computeLuminance();
    double ratio(Color a, Color b) {
      final hi = luminance(a) > luminance(b) ? a : b;
      final lo = hi == a ? b : a;
      return (luminance(hi) + 0.05) / (luminance(lo) + 0.05);
    }

    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      final colors = theme.extension<ItemStateColors>()!;
      for (final state in ItemState.values) {
        final tone = colors.of(state);
        expect(
          ratio(tone.accent, tone.container),
          greaterThanOrEqualTo(3),
          reason: '$state in $name',
        );
      }
      expect(
        ratio(colors.onAir.accent, colors.onAir.container),
        greaterThanOrEqualTo(3),
        reason: 'on air in $name',
      );
    }
  });
}
