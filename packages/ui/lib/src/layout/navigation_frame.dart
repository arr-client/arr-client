import 'package:material_ui/material_ui.dart';

import 'shell_current.dart';

const railBreakpoint = 600.0;

class FrameDestination {
  const FrameDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;

  final IconData selectedIcon;

  final String label;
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
                      icon: Icon(destination.icon),
                      selectedIcon: Icon(destination.selectedIcon),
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
                    icon: Icon(destination.icon),
                    selectedIcon: Icon(destination.selectedIcon),
                    label: destination.label,
                  ),
              ],
            ),
    );
  }
}
