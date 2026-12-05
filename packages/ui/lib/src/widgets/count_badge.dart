import 'package:material_ui/material_ui.dart';

class CountBadge extends StatelessWidget {
  const CountBadge({required this.count, required this.child, super.key});

  final int count;

  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Badge.count(count: count, isLabelVisible: count > 0, child: child),
  );
}
