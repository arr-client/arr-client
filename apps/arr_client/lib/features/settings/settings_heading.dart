library;

import 'package:material_ui/material_ui.dart';

class SettingsHeading extends StatelessWidget {
  const SettingsHeading(this.text, {required this.padding, super.key});

  final String text;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding.add(const EdgeInsets.only(top: 20, bottom: 8)),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}
