import 'package:material_ui/material_ui.dart';

import 'chart_palette.dart';
import 'item_state_colors.dart';

const Color _seedColor = Color(0xFF006A6A);

const Color _black = Color(0xFF000000);

abstract final class ArrTheme {
  static ThemeData light({ColorScheme? dynamicScheme}) {
    assert(dynamicScheme?.brightness != Brightness.dark);
    return ThemeData(
      colorScheme: dynamicScheme ?? ColorScheme.fromSeed(seedColor: _seedColor),
      extensions: const [ItemStateColors.light, ChartPalette.light],
    );
  }

  static ThemeData dark({ColorScheme? dynamicScheme, bool trueBlack = false}) {
    assert(dynamicScheme?.brightness != Brightness.light);
    final scheme =
        dynamicScheme ??
        ColorScheme.fromSeed(
          seedColor: _seedColor,
          brightness: Brightness.dark,
        );
    return ThemeData(
      extensions: const [ItemStateColors.dark, ChartPalette.dark],
      colorScheme: trueBlack
          ? scheme.copyWith(
              surface: _black,
              surfaceDim: _black,
              surfaceContainerLowest: _black,
            )
          : scheme.copyWith(surface: scheme.surfaceDim),
    );
  }
}
