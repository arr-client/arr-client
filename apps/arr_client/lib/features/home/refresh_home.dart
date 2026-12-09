import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../activity/queue/queue_controller.dart';
import '../calendar/calendar_data.dart';
import '../calendar/today.dart';
import '../statistics/statistics_data.dart';
import 'dashboard/indexer_board_data.dart';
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
    reloadIndexerCounts(ref),
  ]);
}

Future<void> reloadIndexerCounts(WidgetRef ref) {
  final today = ref.read(todayProvider);
  final scope = ref.read(scopeProvider);
  if (scope == null) return Future.value();
  final reads = <Future<void>>[];
  for (final (active, _) in scope.providers(CapabilityKind.indexerSearch)) {
    final id = active.instance.id;
    final board = indexerBoardProvider(id);
    if (ref.read(board.exists)) reads.add(ref.read(board.notifier).reload());
    final day = statisticsIndexersProvider(lastDayKey(id, today));
    if (ref.read(day.exists)) reads.add(ref.read(day.notifier).reload());
  }
  return Future.wait(reads);
}

Future<void> reloadImports(WidgetRef ref, {String? instanceId}) => Future.wait([
  ref
      .read(importedOnProvider(ref.read(todayProvider)).notifier)
      .reload(instanceId: instanceId),
  ref.read(recentlyAddedProvider.notifier).reload(instanceId: instanceId),
]);
