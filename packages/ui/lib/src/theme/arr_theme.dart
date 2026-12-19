import 'package:material_ui/material_ui.dart';

import 'chart_palette.dart';
import 'cinema_colors.dart';
import 'item_state_colors.dart';

const Color _seedColor = Color(0xFF006A6A);

const Color _black = Color(0xFF000000);

const Color _darkHighest = Color(0xFF2A2A32);

const Color _trueBlackHighest = Color(0xFF212128);

abstract final class ArrTheme {
  static ThemeData light({ColorScheme? dynamicScheme}) {
    assert(dynamicScheme?.brightness != Brightness.dark);
    return ThemeData(
      colorScheme: dynamicScheme ?? ColorScheme.fromSeed(seedColor: _seedColor),
      extensions: const [
        ItemStateColors.light,
        ChartPalette.light,
        CinemaColors.light,
      ],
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
      extensions: [
        ItemStateColors.dark,
        ChartPalette.dark,
        trueBlack ? CinemaColors.trueBlack : CinemaColors.dark,
      ],
      colorScheme: _darkScheme(
        scheme,
        dynamic: dynamicScheme != null,
        trueBlack: trueBlack,
      ),
    );
  }

  static ColorScheme _darkScheme(
    ColorScheme scheme, {
    required bool dynamic,
    required bool trueBlack,
  }) {
    if (trueBlack) {
      const cinema = CinemaColors.trueBlack;
      return dynamic
          ? scheme.copyWith(
              surface: _black,
              surfaceDim: _black,
              surfaceContainerLowest: _black,
            )
          : scheme.copyWith(
              surface: cinema.canvas,
              surfaceDim: cinema.canvas,
              surfaceContainerLowest: cinema.canvas,
              surfaceContainerLow: cinema.raised,
              surfaceContainer: cinema.raised,
              surfaceContainerHigh: cinema.raisedHigh,
              surfaceContainerHighest: _trueBlackHighest,
            );
    }
    if (dynamic) return scheme.copyWith(surface: scheme.surfaceDim);
    const cinema = CinemaColors.dark;
    return scheme.copyWith(
      surface: cinema.canvas,
      surfaceDim: cinema.canvas,
      surfaceContainerLowest: _black,
      surfaceContainerLow: cinema.raised,
      surfaceContainer: cinema.raised,
      surfaceContainerHigh: cinema.raisedHigh,
      surfaceContainerHighest: _darkHighest,
    );
  }
}
