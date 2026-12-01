import 'package:material_ui/material_ui.dart';

import 'shell_current.dart';

/// From this width on, a navigation rail replaces the bottom bar.
const railBreakpoint = 600.0;

/// One place the bar or rail of a [NavigationFrame] leads to.
class FrameDestination {
  /// Creates a [FrameDestination].
  const FrameDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  /// Its icon while another is chosen.
  final IconData icon;

  /// Its icon while it is chosen.
  final IconData selectedIcon;

  /// Its name.
  final String label;
}

/// The frame around the primary destinations: a bottom bar, or from
/// [railBreakpoint] on a navigation rail, beside [body].
///
/// [body] keeps its state when the width changes between the two.
class NavigationFrame extends StatelessWidget {
  /// Creates a [NavigationFrame].
  const NavigationFrame({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.body,
    super.key,
  });

  /// At least two.
  final List<FrameDestination> destinations;

  /// Which of [destinations] is shown.
  final int selectedIndex;

  /// Told the index of the destination tapped.
  final ValueChanged<int> onSelected;

  /// The screens. It is told by [ShellCurrent] whether something covers them.
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final onTop = ModalRoute.isCurrentOf(context) ?? true;
    final wide = MediaQuery.sizeOf(context).width >= railBreakpoint;
    // The same tree for both, so that turning the device keeps the state of the
    // screens.
    return Scaffold(
      body: Row(
        children: [
          if (wide)
            SafeArea(
              right: false,
              child: NavigationRail(
                scrollable: true,
                labelType: NavigationRailLabelType.all,
                selectedIndex: selectedIndex,
                onDestinationSelected: onSelected,
                destinations: [
                  for (final destination in destinations)
                    NavigationRailDestination(
                      icon: Icon(destination.icon),
                      selectedIcon: Icon(destination.selectedIcon),
                      label: Text(destination.label),
                    ),
                ],
              ),
            )
          else
            const SizedBox.shrink(),
          // The rail keeps clear of the left inset, so the screens beside it
          // must not again. Wrapped in both layouts, to keep their state.
          Expanded(
            // The context below the Scaffold: its MediaQuery already lacks the
            // bottom padding and keyboard that the Scaffold has dealt with.
            child: Builder(
              builder: (context) => MediaQuery.removePadding(
                context: context,
                removeLeft: wide,
                child: ShellCurrent(isCurrent: onTop, child: body),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: onSelected,
              destinations: [
                for (final destination in destinations)
                  NavigationDestination(
                    icon: Icon(destination.icon),
                    selectedIcon: Icon(destination.selectedIcon),
                    label: destination.label,
                  ),
              ],
            ),
    );
  }
}
