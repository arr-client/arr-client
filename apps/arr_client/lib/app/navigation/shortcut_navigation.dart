import 'dart:async';

import 'package:go_router/go_router.dart';

import '../platform/launcher_shortcuts.dart';
import 'destinations.dart';
import 'locations.dart';

void openShortcut(GoRouter router, LauncherShortcut shortcut) {
  switch (shortcut) {
    case LauncherShortcut.tonight:
      router.go(tonightLocation());
    case LauncherShortcut.discover:
      router.go(destinationLocation(AppDestination.discover));
    case LauncherShortcut.activity:
      router.go(destinationLocation(AppDestination.activity));
    case LauncherShortcut.search:
      _overHome(router, searchLocation);
    case LauncherShortcut.calendar:
      _overHome(router, calendarPath);
  }
}

void _overHome(GoRouter router, String location) {
  router.go(destinationLocation(AppDestination.home));
  unawaited(router.push<void>(location));
}
