import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

class ServiceMark extends StatelessWidget {
  const ServiceMark({this.descriptor, this.size = 48, super.key});

  final ModuleDescriptor? descriptor;

  final double size;

  @override
  Widget build(BuildContext context) {
    final accent =
        descriptor?.accent ?? ServiceStatusColors.of(context).neutral.accent;
    final onAccent =
        ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
        ? Colors.white
        : Colors.black87;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: accent,
          borderRadius: BorderRadius.circular(size * 0.25),
        ),
        alignment: Alignment.center,
        child: Icon(
          descriptor?.icon ?? Icons.help_outline,
          size: size * 0.58,
          color: onAccent,
        ),
      ),
    );
  }
}
