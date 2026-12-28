import 'package:material_ui/material_ui.dart';

import '../theme/cinema_text.dart';

abstract final class SectionSpacing {
  static const headingToContent = 8.0;

  static const betweenSections = 24.0;
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {this.maxLines = 3, super.key});

  final String text;

  final int maxLines;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: CinemaText.railHeading(context),
    ),
  );
}
