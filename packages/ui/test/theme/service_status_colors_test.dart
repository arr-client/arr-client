import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

void main() {
  final themes = [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
    ('true black', ArrTheme.dark(trueBlack: true)),
  ];

  for (final (name, theme) in themes) {
    final items = theme.extension<ItemStateColors>()!;
    final status = ServiceStatusColors(items);
    final surface = theme.colorScheme.surface;

    test(
      'the $name service statuses are the item states of the same meaning',
      () {
        expect(status.connected, items.downloaded);
        expect(status.warning, items.needsAttention);
        expect(status.problem, items.missing);
        expect(status.unauthorised, items.missing);
        expect(status.neutral, items.unmonitored);
      },
    );

    test('the $name service statuses are readable', () {
      for (final tone in [
        status.connected,
        status.warning,
        status.problem,
        status.unauthorised,
        status.neutral,
      ]) {
        expect(
          _contrast(tone.container, tone.onContainer),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrast(tone.container, tone.accent),
          greaterThanOrEqualTo(4.5),
        );
        expect(_contrast(surface, tone.accent), greaterThanOrEqualTo(3));
      }
    });
  }

  test('the context reads the same colours as the theme extension', () {
    expect(ServiceStatusColors.light.items, ItemStateColors.light);
    expect(ServiceStatusColors.dark.items, ItemStateColors.dark);
    expect(
      ArrTheme.light().extension<ItemStateColors>(),
      ServiceStatusColors.light.items,
    );
    expect(
      ArrTheme.dark().extension<ItemStateColors>(),
      ServiceStatusColors.dark.items,
    );
    expect(
      ArrTheme.dark(trueBlack: true).extension<ItemStateColors>(),
      ServiceStatusColors.dark.items,
    );
  });

  testWidgets(
    'a dark page without the extension still reads the dark colours',
    (tester) async {
      late ServiceStatusColors read;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: Builder(
            builder: (context) {
              read = ServiceStatusColors.of(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(read.connected, ItemStateColors.dark.downloaded);
    },
  );

  test('the same hue stands for the same meaning', () {
    double gap(Color color, double hue) {
      final difference = (HSVColor.fromColor(color).hue - hue).abs();
      return difference > 180 ? 360 - difference : difference;
    }

    for (final (_, theme) in themes) {
      final status = ServiceStatusColors(theme.extension<ItemStateColors>()!);
      expect(gap(status.problem.accent, 3), lessThanOrEqualTo(8));
      expect(gap(status.unauthorised.accent, 3), lessThanOrEqualTo(8));
      expect(gap(status.connected.accent, 129), lessThanOrEqualTo(8));
      expect(gap(status.warning.accent, 25), lessThanOrEqualTo(8));
      expect(
        HSVColor.fromColor(status.neutral.accent).saturation,
        lessThan(0.12),
      );
    }
  });
}
