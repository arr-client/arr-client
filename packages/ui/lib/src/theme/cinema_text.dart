import 'package:material_ui/material_ui.dart';

import 'cinema_colors.dart';

abstract final class CinemaText {
  static TextStyle heroTitle(BuildContext context) => _base(context)
      .displaySmall!
      .copyWith(
        fontWeight: FontWeight.w700,
        color: CinemaColors.of(context).text,
      );

  static TextStyle railHeading(BuildContext context) => _base(context)
      .titleLarge!
      .copyWith(
        fontWeight: FontWeight.w600,
        color: CinemaColors.of(context).text,
      );

  static TextStyle cardTitle(BuildContext context) =>
      _base(context).titleSmall!.copyWith(color: CinemaColors.of(context).text);

  static TextStyle reason(BuildContext context) =>
      _base(context).bodyMedium!
          .copyWith(color: CinemaColors.of(context).textMuted);

  static TextStyle stamp(BuildContext context) =>
      _base(context).labelSmall!
          .copyWith(color: CinemaColors.of(context).textDim);

  static TextTheme _base(BuildContext context) => Theme.of(context).textTheme;
}
