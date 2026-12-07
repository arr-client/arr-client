import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../features/activity/queue/queue_view_controller.dart';
import '../../features/activity/queue/queue_watch.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../providers.dart';
import 'destinations.dart';

final reselectedProvider =
    NotifierProvider.family<Reselected, int, AppDestination>(
      (destination) => Reselected(),
    );

class Reselected extends Notifier<int> {
  @override
  int build() => 0;

  void count() => state++;
}

class AppShell extends ConsumerWidget {
  const AppShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(scopeProvider);
    final offered = Navigation.of(scope).destinations;
    final current = AppDestination.values[shell.currentIndex];
    final shown = [
      for (final destination in AppDestination.values)
        if (offered.contains(destination) ||
            scope == null && destination == current)
          destination,
    ];

    final onTop = ModalRoute.isCurrentOf(context) ?? true;
    if (onTop && !shown.contains(current)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) shell.goBranch(AppDestination.home.index);
      });
    }
    final selected = shown.contains(current) ? shown.indexOf(current) : 0;

    void select(int index) {
      final branch = shown[index].index;
      final again = branch == shell.currentIndex;
      if (again) {
        ref.read(reselectedProvider(shown[index]).notifier).count();
      }
      shell.goBranch(branch, initialLocation: again);
    }

    final strings = AppLocalizations.of(context);
    final alerts = ref.watch(queueAlertsProvider);
    return QueueWatch(
      child: NavigationFrame(
        selectedIndex: selected,
        onSelected: select,
        destinations: [
          for (final destination in shown)
            FrameDestination(
              icon: destinationIcon(destination),
              selectedIcon: _selectedIcon(destination),
              label: destinationLabel(strings, destination),
              badge: destination == AppDestination.activity && alerts.count > 0
                  ? FrameBadge(
                      count: alerts.count,
                      state: alerts.errors > 0
                          ? ItemState.missing
                          : ItemState.needsAttention,
                      label: strings.navActivityAlerts(
                        alerts.count,
                        alerts.errors,
                      ),
                    )
                  : null,
            ),
        ],
        body: shell,
      ),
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

String destinationLabel(AppLocalizations strings, AppDestination destination) =>
    switch (destination) {
      AppDestination.home => strings.navHome,
      AppDestination.library => strings.navLibrary,
      AppDestination.discover => strings.navDiscover,
      AppDestination.activity => strings.navActivity,
      AppDestination.more => strings.navMore,
    };

IconData destinationIcon(AppDestination destination) => switch (destination) {
  AppDestination.home => Icons.home_outlined,
  AppDestination.library => Icons.video_library_outlined,
  AppDestination.discover => Icons.explore_outlined,
  AppDestination.activity => Icons.downloading_outlined,
  AppDestination.more => Icons.menu_outlined,
};
