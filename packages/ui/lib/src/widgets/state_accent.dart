import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/item_state_colors.dart';

class StateAccent extends StatelessWidget {
  const StateAccent({required this.state, required this.child, super.key});

  final ItemState state;

  final Widget child;

  static const barWidth = 4.0;

  static Color tint(BuildContext context, ItemState state) =>
      ItemStateColors.ofContext(context).of(state).container;

  @override
  Widget build(BuildContext context) {
    final accent = ItemStateColors.ofContext(context).of(state).accent;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          width: barWidth,
          child: ExcludeSemantics(
            child: IgnorePointer(child: ColoredBox(color: accent)),
          ),
        ),
      ],
    );
  }
}
