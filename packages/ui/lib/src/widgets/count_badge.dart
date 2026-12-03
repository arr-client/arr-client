import 'package:material_ui/material_ui.dart';

/// An icon with a count badge that a screen reader does not read.
///
/// The button around it names itself and says the count in its tooltip; the
/// badge's own number would otherwise be read as the button's name.
class CountBadge extends StatelessWidget {
  const CountBadge({required this.count, required this.child, super.key});

  /// How many are on; the badge is hidden at zero.
  final int count;

  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Badge.count(count: count, isLabelVisible: count > 0, child: child),
  );
}
