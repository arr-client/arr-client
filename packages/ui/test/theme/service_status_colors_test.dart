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
  for (final (name, colors) in [
    ('light', ServiceStatusColors.light),
    ('dark', ServiceStatusColors.dark),
  ]) {
    test('the $name colours are readable', () {
      for (final tone in [
        colors.connected,
        colors.warning,
        colors.problem,
        colors.unauthorised,
        colors.neutral,
      ]) {
        expect(
          _contrast(tone.container, tone.onContainer),
          greaterThanOrEqualTo(4.5),
        );
        expect(_contrast(tone.container, tone.accent), greaterThanOrEqualTo(3));
      }
    });
  }

  test('both themes carry them', () {
    expect(
      ArrTheme.light().extension<ServiceStatusColors>(),
      ServiceStatusColors.light,
    );
    expect(
      ArrTheme.dark().extension<ServiceStatusColors>(),
      ServiceStatusColors.dark,
    );
  });
}
