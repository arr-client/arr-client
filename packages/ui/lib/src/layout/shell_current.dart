import 'package:material_ui/material_ui.dart';

/// Tells what is inside a frame whether anything covers that frame, which the
/// routes inside it cannot know: they stay current under a page or dialog above
/// it.
class ShellCurrent extends InheritedWidget {
  /// Creates a [ShellCurrent].
  const ShellCurrent({
    required this.isCurrent,
    required super.child,
    super.key,
  });

  /// Whether nothing covers the frame.
  final bool isCurrent;

  /// True outside a frame, where a screen's own route says it.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellCurrent>()?.isCurrent ??
      true;

  @override
  bool updateShouldNotify(ShellCurrent oldWidget) =>
      isCurrent != oldWidget.isCurrent;
}
