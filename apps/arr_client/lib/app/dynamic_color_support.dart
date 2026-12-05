import 'package:material_ui/material_ui.dart';

class DynamicColorSupport extends InheritedWidget {
  const DynamicColorSupport({
    required this.available,
    required super.child,
    super.key,
  });

  final bool available;

  static bool of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<DynamicColorSupport>()
          ?.available ??
      false;

  @override
  bool updateShouldNotify(DynamicColorSupport oldWidget) =>
      available != oldWidget.available;
}
