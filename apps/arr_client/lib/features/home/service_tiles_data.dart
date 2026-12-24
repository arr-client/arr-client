library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../calendar/calendar_data.dart';
import '../calendar/service_answer.dart';
import '../calendar/today.dart';
import 'dashboard/client_board_data.dart';
import 'dashboard/indexer_board_data.dart';
import 'dashboard/request_board_data.dart';
import 'dashboard/subtitle_board_data.dart';
import 'home_data.dart';

Map<String, ServiceFailure> homeReadFailures(
  WidgetRef ref,
  List<Instance> instances, {
  bool boards = true,
}) {
  final today = ref.watch(todayProvider);
  final scope = ref.watch(scopeProvider);
  final upcoming = ref.watch(calendarEventsProvider(upcomingRange(today)));
  final added = ref.watch(recentlyAddedProvider);
  ServiceFailure? failureOf<T>(ServiceAnswers<T>? answers, String id) =>
      answers?.where((answer) => answer.instanceId == id).firstOrNull?.failure;
  ServiceFailure? boardFailure(Instance instance) {
    final active = scope?.instance(instance.id);
    if (active == null) return null;
    final id = instance.id;
    return switch ((
      active.capability(CapabilityKind.request),
      active.capability(CapabilityKind.indexerSearch),
      active.capability(CapabilityKind.downloadProgress),
      active.capability(CapabilityKind.subtitle),
    )) {
      (RequestOverview(), _, _, _) => failureOf(
        ref.watch(requestBoardProvider(id)),
        id,
      ),
      (_, IndexerStatistics(), _, _) => failureOf(
        ref.watch(indexerBoardProvider(id)),
        id,
      ),
      (_, _, TorrentClientOverview(), _) => failureOf(
        ref.watch(clientBoardProvider(id)),
        id,
      ),
      (_, _, _, SubtitleOverview()) => failureOf(
        ref.watch(subtitleBoardProvider(id)),
        id,
      ),
      _ => null,
    };
  }

  return {
    for (final instance in instances)
      instance.id:
          ?(failureOf(upcoming, instance.id) ??
          failureOf(added, instance.id) ??
          (boards ? boardFailure(instance) : null)),
  };
}
