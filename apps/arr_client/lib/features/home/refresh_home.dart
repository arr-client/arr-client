import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../activity/queue/queue_controller.dart';
import '../calendar/calendar_data.dart';
import '../calendar/today.dart';
import '../discover/saved_titles_data.dart';
import 'dashboard/client_board_data.dart';
import 'dashboard/indexer_board_data.dart';
import 'dashboard/missing_board_data.dart';
import 'dashboard/request_board_data.dart';
import 'dashboard/subtitle_board_data.dart';
import 'home_data.dart';
import 'home_trending.dart';
import 'library_suggestions.dart';

Future<void> refreshHome(WidgetRef ref) =>
    Future.wait([ref.read(queueProvider.notifier).refresh(), reloadHome(ref)]);

Future<void> reloadHome(WidgetRef ref) {
  final today = ref.read(todayProvider);
  return Future.wait([
    ref.read(calendarEventsProvider(upcomingRange(today)).notifier).reload(),
    reloadImports(ref),
    reloadBoardCounts(ref),
    reloadTrending(ref),
    Future.sync(() => ref.read(savedReloadProvider.notifier).again()),
    if (ref.read(libraryHeldProvider.exists))
      ref.read(libraryHeldProvider.notifier).reload(),
  ]);
}

Future<void> reloadBoardCounts(WidgetRef ref) {
  final scope = ref.read(scopeProvider);
  if (scope == null) return Future.value();
  final reads = <Future<void>>[];
  for (final (active, _) in scope.providers(CapabilityKind.indexerSearch)) {
    final id = active.instance.id;
    final board = indexerBoardProvider(id);
    if (ref.read(board.exists)) reads.add(ref.read(board.notifier).reload());
    final day = lastDayProvider(id);
    if (ref.read(day.exists)) reads.add(ref.read(day.notifier).reload());
  }
  for (final (active, provider) in scope.providers(CapabilityKind.subtitle)) {
    if (provider is! SubtitleOverview) continue;
    final summary = subtitleBoardProvider(active.instance.id);
    if (ref.read(summary.exists)) {
      reads.add(ref.read(summary.notifier).reload());
    }
    final waiting = subtitleWaitingProvider(active.instance.id);
    if (ref.read(waiting.exists)) {
      reads.add(ref.read(waiting.notifier).reload());
    }
    final providers = subtitleProvidersProvider(active.instance.id);
    if (ref.read(providers.exists)) {
      reads.add(ref.read(providers.notifier).reload());
    }
  }
  for (final (active, provider) in scope.providers(CapabilityKind.command)) {
    if (provider is! LibraryCommands) continue;
    final missing = missingBoardProvider(active.instance.id);
    if (ref.read(missing.exists)) {
      reads.add(ref.read(missing.notifier).reload());
    }
  }
  for (final (active, provider) in scope.providers(
    CapabilityKind.downloadProgress,
  )) {
    if (provider is! TorrentClientOverview) continue;
    final summary = clientBoardProvider(active.instance.id);
    if (ref.read(summary.exists)) {
      reads.add(ref.read(summary.notifier).reload());
    }
  }
  for (final (active, provider) in scope.providers(CapabilityKind.request)) {
    if (provider is! RequestOverview) continue;
    final board = requestBoardProvider(active.instance.id);
    if (ref.read(board.exists)) {
      reads.add(ref.read(board.notifier).reload());
    }
  }
  return Future.wait(reads);
}

Future<void> reloadImports(WidgetRef ref, {String? instanceId}) => Future.wait([
  ref
      .read(importedOnProvider(ref.read(todayProvider)).notifier)
      .reload(instanceId: instanceId),
  ref.read(recentlyAddedProvider.notifier).reload(instanceId: instanceId),
]);
