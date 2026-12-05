import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/item_state_colors.dart';

/// Marks a row or card with the colour of an item's state: a bar along its
/// start edge, over the tint [StateAccent.tint] gives its background.
///
/// The colour only helps. The row must also say the state in words and an icon.
class StateAccent extends StatelessWidget {
  /// Creates a [StateAccent] for [state].
  const StateAccent({required this.state, required this.child, super.key});

  /// The state whose colour marks [child].
  final ItemState state;

  /// The row. It paints the tint itself (a tile's `tileColor`), so that its
  /// ink shows.
  final Widget child;

  /// The width of the bar.
  static const barWidth = 4.0;

  /// The background for text on a row of [state].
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
