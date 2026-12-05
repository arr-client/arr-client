import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/item_state_colors.dart';
import 'shell_current.dart';

const railBreakpoint = 600.0;

class FrameBadge {
  const FrameBadge({
    required this.count,
    required this.state,
    required this.label,
  });

  final int count;

  final ItemState state;

  final String label;
}

class FrameDestination {
  const FrameDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.badge,
  });

  final IconData icon;

  final IconData selectedIcon;

  final String label;

  final FrameBadge? badge;

  Widget iconWidget(BuildContext context, IconData data) {
    final icon = Icon(data);
    final badge = this.badge;
    if (badge == null || badge.count <= 0) return icon;
    final tone = ItemStateColors.ofContext(context).of(badge.state);
    return Semantics(
      label: badge.label,
      child: Badge(
        label: ExcludeSemantics(child: Text('${badge.count}')),
        backgroundColor: tone.container,
        textColor: tone.onContainer,
        child: icon,
      ),
    );
  }
}

class NavigationFrame extends StatelessWidget {
  const NavigationFrame({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.body,
    super.key,
  });

  final List<FrameDestination> destinations;

  final int selectedIndex;

  final ValueChanged<int> onSelected;

  final Widget body;

  @override
  Widget build(BuildContext context) {
    final onTop = ModalRoute.isCurrentOf(context) ?? true;
    final wide = MediaQuery.sizeOf(context).width >= railBreakpoint;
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
                      icon: destination.iconWidget(context, destination.icon),
                      selectedIcon: destination.iconWidget(
                        context,
                        destination.selectedIcon,
                      ),
                      label: Text(destination.label),
                    ),
                ],
              ),
            )
          else
            const SizedBox.shrink(),
          Expanded(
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
                    icon: destination.iconWidget(context, destination.icon),
                    selectedIcon: destination.iconWidget(
                      context,
                      destination.selectedIcon,
                    ),
                    label: destination.label,
                  ),
              ],
            ),
    );
  }
}
