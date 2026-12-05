import 'package:material_ui/material_ui.dart';

class ShellCurrent extends InheritedWidget {
  const ShellCurrent({
    required this.isCurrent,
    required super.child,
    super.key,
  });

  final bool isCurrent;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellCurrent>()?.isCurrent ??
      true;

  @override
  bool updateShouldNotify(ShellCurrent oldWidget) =>
      isCurrent != oldWidget.isCurrent;
}
