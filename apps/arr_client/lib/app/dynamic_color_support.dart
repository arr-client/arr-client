import 'package:material_ui/material_ui.dart';

/// Tells the screens below whether the device offers colours to follow, which
/// is what the dynamic colour setting needs (Android 12 and later).
class DynamicColorSupport extends InheritedWidget {
  const DynamicColorSupport({
    required this.available,
    required super.child,
    super.key,
  });

  /// False also until the device has answered.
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
