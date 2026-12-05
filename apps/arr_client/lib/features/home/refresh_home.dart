import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../activity/queue/queue_controller.dart';
import '../calendar/calendar_data.dart';
import '../calendar/today.dart';
import 'home_data.dart';
import 'requests_data.dart';

Future<void> refreshHome(WidgetRef ref) =>
    Future.wait([ref.read(queueProvider.notifier).refresh(), reloadHome(ref)]);

Future<void> reloadHome(WidgetRef ref) {
  final today = ref.read(todayProvider);
  return Future.wait([
    ref.read(calendarEventsProvider(upcomingRange(today)).notifier).reload(),
    reloadImports(ref),
    ref.read(healthProvider.notifier).reload(),
    ref.read(diskSpaceProvider.notifier).reload(),
    for (final which in HomeRequests.values)
      ref.read(homeRequestsProvider(which).notifier).reload(),
  ]);
}

Future<void> reloadImports(WidgetRef ref, {String? instanceId}) => Future.wait([
  ref
      .read(importedOnProvider(ref.read(todayProvider)).notifier)
      .reload(instanceId: instanceId),
  ref.read(recentlyAddedProvider.notifier).reload(instanceId: instanceId),
]);
