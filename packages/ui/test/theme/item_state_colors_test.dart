import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../widgets/app.dart';

double _ratio(Color a, Color b) {
  final hi = a.computeLuminance() > b.computeLuminance() ? a : b;
  final lo = identical(hi, a) ? b : a;
  return (hi.computeLuminance() + 0.05) / (lo.computeLuminance() + 0.05);
}

void main() {
  for (final theme in [
    ArrTheme.light(),
    ArrTheme.dark(),
    ArrTheme.dark(trueBlack: true),
  ]) {
    final colors = theme.extension<ItemStateColors>()!;
    for (final state in ItemState.values) {
      final tone = colors.of(state);
      final reason = '$state in the ${theme.brightness} theme';
      final scheme = theme.colorScheme;

      test('text on $reason has 4.5:1', () {
        expect(
          _ratio(tone.onContainer, tone.container),
          greaterThanOrEqualTo(4.5),
        );
        expect(_ratio(tone.accent, tone.container), greaterThanOrEqualTo(4.5));
        expect(
          _ratio(scheme.onSurface, tone.container),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _ratio(scheme.onSurfaceVariant, tone.container),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('the bar of $reason has 3:1 on the page', () {
        expect(_ratio(tone.accent, scheme.surface), greaterThanOrEqualTo(3));
      });
    }
  }

  for (final theme in [
    ArrTheme.light(),
    ArrTheme.dark(),
    ArrTheme.dark(trueBlack: true),
  ]) {
    final tone = theme.extension<ItemStateColors>()!.onAir;
    final scheme = theme.colorScheme;
    final reason = 'on air in the ${theme.brightness} theme';

    test('text of $reason has 4.5:1', () {
      expect(
        _ratio(tone.onContainer, tone.container),
        greaterThanOrEqualTo(4.5),
      );
      expect(_ratio(tone.accent, tone.container), greaterThanOrEqualTo(4.5));
      expect(
        _ratio(scheme.onSurface, tone.container),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _ratio(scheme.onSurfaceVariant, tone.container),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('the bar of $reason has 3:1 on the page', () {
      expect(_ratio(tone.accent, scheme.surface), greaterThanOrEqualTo(3));
    });

    test('the bar of $reason differs from every state', () {
      final colors = theme.extension<ItemStateColors>()!;
      for (final state in ItemState.values) {
        expect(colors.of(state).accent, isNot(tone.accent), reason: '$state');
        expect(colors.of(state).container, isNot(tone.container));
      }
    });
  }

  testWidgets('a bar and a chip take the colours of a tone and its words', (
    tester,
  ) async {
    final tone = ItemStateColors.light.onAir;
    await tester.pumpWidget(
      testApp(
        StateAccent.toned(
          tone: tone,
          child: StateChip(tone: tone, icon: Icons.live_tv, text: 'On air'),
        ),
      ),
    );

    expect(find.text('On air'), findsOneWidget);
    expect(find.byIcon(Icons.live_tv), findsOneWidget);
    final box = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(StateChip),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect((box.decoration as BoxDecoration).color, tone.container);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is ColoredBox && widget.color == tone.accent,
      ),
      findsOneWidget,
    );
  });

  test('missing is red, downloading purple and downloaded green', () {
    const colors = ItemStateColors.light;
    expect(colors.missing.accent.r, greaterThan(colors.missing.accent.b));
    expect(
      colors.downloading.accent.b,
      greaterThan(colors.downloading.accent.g),
    );
    expect(colors.downloaded.accent.g, greaterThan(colors.downloaded.accent.r));
    final accents = {
      for (final state in ItemState.values) colors.of(state).accent,
    };
    expect(accents, hasLength(ItemState.values.length));
  });

  testWidgets('every state shows its icon and word on its own colour', (
    tester,
  ) async {
    await tester.pumpWidget(
      testApp(
        ListView(
          children: [
            for (final state in ItemState.values)
              StateAccent(state: state, child: ItemStateLine(state)),
          ],
        ),
      ),
    );
    for (final state in ItemState.values) {
      final line = find.byWidgetPredicate(
        (widget) => widget is ItemStateLine && widget.state == state,
      );
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: line, matching: find.byType(DecoratedBox)).first,
      );
      expect(
        (box.decoration as BoxDecoration).color,
        ItemStateColors.light.of(state).container,
        reason: '$state',
      );
      expect(
        find.descendant(of: line, matching: find.byIcon(state.stateIcon)),
        findsOneWidget,
      );
    }
  });
}
