library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

class SettingsHeading extends StatelessWidget {
  const SettingsHeading(this.text, {required this.padding, super.key});

  final String text;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding.add(
      const EdgeInsets.only(
        top: SectionSpacing.betweenSections,
        bottom: SectionSpacing.headingToContent,
      ),
    ),
    child: SectionHeading(text),
  );
}
