import 'package:material_ui/material_ui.dart';

@immutable
class ChartPalette extends ThemeExtension<ChartPalette> {
  const ChartPalette({required this.categories, required this.other});

  static const size = 8;

  static const light = ChartPalette(
    categories: [
      Color(0xFF0B5FA5),
      Color(0xFF00796B),
      Color(0xFFB3266F),
      Color(0xFF8A6100),
      Color(0xFF4A5BC4),
      Color(0xFF5C7000),
      Color(0xFF8D4B2F),
      Color(0xFF546E7A),
    ],
    other: Color(0xFF6B6B6B),
  );

  static const dark = ChartPalette(
    categories: [
      Color(0xFF6FB1F0),
      Color(0xFF4DD0BE),
      Color(0xFFF58AC0),
      Color(0xFFE6B84A),
      Color(0xFF9DA9FF),
      Color(0xFFBCD04A),
      Color(0xFFE39A7A),
      Color(0xFF9FB4BF),
    ],
    other: Color(0xFFA8A8A8),
  );

  final List<Color> categories;

  final Color other;

  Color at(int index) => categories[index % categories.length];

  static ChartPalette ofContext(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<ChartPalette>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  ChartPalette copyWith() => this;

  @override
  ChartPalette lerp(ChartPalette? other, double t) {
    if (other == null) return this;
    return ChartPalette(
      categories: [
        for (var i = 0; i < categories.length; i++)
          Color.lerp(categories[i], other.categories[i], t)!,
      ],
      other: Color.lerp(this.other, other.other, t)!,
    );
  }
}
