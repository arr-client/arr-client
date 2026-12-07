import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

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
    final palette = theme.extension<ChartPalette>()!;
    final states = theme.extension<ItemStateColors>()!;
    final surface = theme.colorScheme.surface;
    final reason = 'the ${theme.brightness} theme';

    test('every slice colour of $reason has 3:1 on the page', () {
      expect(palette.categories, hasLength(ChartPalette.size));
      for (final color in [...palette.categories, palette.other]) {
        expect(_ratio(color, surface), greaterThanOrEqualTo(3));
      }
    });

    test('the slice colours of $reason are all different', () {
      final all = [...palette.categories, palette.other];
      expect(all.toSet(), hasLength(all.length));
    });

    test('no slice colour of $reason is a state colour', () {
      final accents = {
        for (final state in ItemState.values) states.of(state).accent,
      };
      for (final color in [...palette.categories, palette.other]) {
        expect(accents, isNot(contains(color)));
      }
    });

    test('a slice index past the end of $reason wraps round', () {
      expect(palette.at(ChartPalette.size), palette.at(0));
    });
  }
}
