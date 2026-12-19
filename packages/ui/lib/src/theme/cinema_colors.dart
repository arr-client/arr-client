import 'package:material_ui/material_ui.dart';

@immutable
class CinemaColors extends ThemeExtension<CinemaColors> {
  const CinemaColors({
    required this.canvas,
    required this.raised,
    required this.raisedHigh,
    required this.text,
    required this.textMuted,
    required this.textDim,
    required this.accent,
    required this.scrim,
  });

  static const light = CinemaColors(
    canvas: Color(0xFFF7F7FA),
    raised: Color(0xFFFFFFFF),
    raisedHigh: Color(0xFFEDEDF2),
    text: Color(0xFF16161B),
    textMuted: Color(0xFF45454F),
    textDim: Color(0xFF5C5C66),
    accent: Color(0xFF6B5500),
    scrim: Color(0xD9000000),
  );

  static const dark = CinemaColors(
    canvas: Color(0xFF0E0E11),
    raised: Color(0xFF17171C),
    raisedHigh: Color(0xFF212128),
    text: Color(0xFFF2F2F5),
    textMuted: Color(0xFFA3A3AD),
    textDim: Color(0xFF8A8A94),
    accent: Color(0xFFFFD23F),
    scrim: Color(0xD9000000),
  );

  static const trueBlack = CinemaColors(
    canvas: Color(0xFF000000),
    raised: Color(0xFF0E0E11),
    raisedHigh: Color(0xFF17171C),
    text: Color(0xFFF2F2F5),
    textMuted: Color(0xFFA3A3AD),
    textDim: Color(0xFF8A8A94),
    accent: Color(0xFFFFD23F),
    scrim: Color(0xD9000000),
  );

  final Color canvas;

  final Color raised;

  final Color raisedHigh;

  final Color text;

  final Color textMuted;

  final Color textDim;

  final Color accent;

  final Color scrim;

  static CinemaColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<CinemaColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  LinearGradient get scrimGradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [scrim.withAlpha(0), scrim],
  );

  @override
  CinemaColors copyWith({
    Color? canvas,
    Color? raised,
    Color? raisedHigh,
    Color? text,
    Color? textMuted,
    Color? textDim,
    Color? accent,
    Color? scrim,
  }) => CinemaColors(
    canvas: canvas ?? this.canvas,
    raised: raised ?? this.raised,
    raisedHigh: raisedHigh ?? this.raisedHigh,
    text: text ?? this.text,
    textMuted: textMuted ?? this.textMuted,
    textDim: textDim ?? this.textDim,
    accent: accent ?? this.accent,
    scrim: scrim ?? this.scrim,
  );

  @override
  CinemaColors lerp(CinemaColors? other, double t) {
    if (other == null) return this;
    return CinemaColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      raised: Color.lerp(raised, other.raised, t)!,
      raisedHigh: Color.lerp(raisedHigh, other.raisedHigh, t)!,
      text: Color.lerp(text, other.text, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      textDim: Color.lerp(textDim, other.textDim, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      scrim: Color.lerp(scrim, other.scrim, t)!,
    );
  }
}
