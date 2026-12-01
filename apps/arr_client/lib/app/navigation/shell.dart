import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../providers.dart';
import 'destinations.dart';

/// How often a destination was chosen while it already was the current one,
/// which closes what its list has open beside it.
final reselectedProvider =
    NotifierProvider.family<Reselected, int, AppDestination>(
      (destination) => Reselected(),
    );

class Reselected extends Notifier<int> {
  @override
  int build() => 0;

  void count() => state++;
}

/// The frame around the primary destinations: a bottom bar or a rail with those
/// the active profile offers.
class AppShell extends ConsumerWidget {
  const AppShell({required this.shell, super.key});

  /// Has one branch for each [AppDestination], in their order.
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(scopeProvider);
    final offered = Navigation.of(scope).destinations;
    final current = AppDestination.values[shell.currentIndex];
    // While switching profile it is not yet known what stays.
    final shown = [
      for (final destination in AppDestination.values)
        if (offered.contains(destination) ||
            scope == null && destination == current)
          destination,
    ];

    // The current destination has gone: leave it for Home, but not from under
    // a page that is open above. Asking for the route rebuilds this when that
    // page is closed.
    final onTop = ModalRoute.isCurrentOf(context) ?? true;
    if (onTop && !shown.contains(current)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) shell.goBranch(AppDestination.home.index);
      });
    }
    final selected = shown.contains(current) ? shown.indexOf(current) : 0;

    void select(int index) {
      final branch = shown[index].index;
      // Choosing the current one again goes back to its first page.
      final again = branch == shell.currentIndex;
      if (again) {
        ref.read(reselectedProvider(shown[index]).notifier).count();
      }
      shell.goBranch(branch, initialLocation: again);
    }

    final strings = AppLocalizations.of(context);
    return NavigationFrame(
      selectedIndex: selected,
      onSelected: select,
      destinations: [
        for (final destination in shown)
          FrameDestination(
            icon: destinationIcon(destination),
            selectedIcon: _selectedIcon(destination),
            label: destinationLabel(strings, destination),
          ),
      ],
      body: shell,
    );
  }

  static IconData _selectedIcon(AppDestination destination) =>
      switch (destination) {
        AppDestination.home => Icons.home,
        AppDestination.library => Icons.video_library,
        AppDestination.discover => Icons.explore,
        AppDestination.activity => Icons.downloading,
        AppDestination.more => Icons.menu,
      };
}

/// The name of a primary destination.
String destinationLabel(AppLocalizations strings, AppDestination destination) =>
    switch (destination) {
      AppDestination.home => strings.navHome,
      AppDestination.library => strings.navLibrary,
      AppDestination.discover => strings.navDiscover,
      AppDestination.activity => strings.navActivity,
      AppDestination.more => strings.navMore,
    };

/// The icon of a primary destination that is not the current one.
IconData destinationIcon(AppDestination destination) => switch (destination) {
  AppDestination.home => Icons.home_outlined,
  AppDestination.library => Icons.video_library_outlined,
  AppDestination.discover => Icons.explore_outlined,
  AppDestination.activity => Icons.downloading_outlined,
  AppDestination.more => Icons.menu_outlined,
};
