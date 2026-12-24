library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../activity/queue/queue_controller.dart';
import '../calendar/calendar_data.dart';
import '../calendar/service_answer.dart';
import '../calendar/today.dart';
import 'dashboard/client_board_data.dart';
import 'dashboard/indexer_board_data.dart';
import 'dashboard/request_board_data.dart';
import 'home_data.dart';

enum TileStatus {
  ready,
  signedOut,
  unreachable,
  checking,
  notChecked,
  unsupported,
}

enum TileCounterKind {
  downloading,
  newToday,
  upcoming,
  requestsProcessing,
  requestsAvailable,
  indexersOn,
  indexersOff,
  queries,
  grabs,
  torrentsCompleted,
  downSpeed,
  upSpeed,
}

typedef TileCounter = ({TileCounterKind kind, int? count});

final class ServiceTileInfo {
  const ServiceTileInfo({
    required this.instance,
    required this.module,
    required this.status,
    required this.counters,
  });

  final Instance instance;

  final ServiceModule? module;

  final TileStatus status;
  final List<TileCounter> counters;
}

Map<String, ServiceFailure> homeReadFailures(
  WidgetRef ref,
  List<Instance> instances,
) {
  final today = ref.watch(todayProvider);
  final queues = ref.watch(queueProvider);
  final upcoming = ref.watch(calendarEventsProvider(upcomingRange(today)));
  final imports = ref.watch(importedOnProvider(today));
  ServiceFailure? failureOf<T>(ServiceAnswers<T>? answers, String id) =>
      answers?.where((answer) => answer.instanceId == id).firstOrNull?.failure;
  return {
    for (final instance in instances)
      instance.id:
          ?(queues.queue(instance.id)?.failure ??
          failureOf(upcoming, instance.id) ??
          failureOf(imports, instance.id)),
  };
}

List<ServiceTileInfo> serviceTiles(WidgetRef ref, List<Instance> instances) {
  final scope = ref.watch(scopeProvider);
  final modules = ref.watch(appServicesProvider).modules;
  final today = ref.watch(todayProvider);
  final queues = ref.watch(queueProvider);
  final upcoming = ref.watch(calendarEventsProvider(upcomingRange(today)));
  final imports = ref.watch(importedOnProvider(today));

  final now = ref.read(clockProvider)();

  ServiceAnswer<T>? of<T>(ServiceAnswers<T>? answers, String id) =>
      answers?.where((answer) => answer.instanceId == id).firstOrNull;

  return [
    for (final instance in instances)
      if (instance.enabled)
        () {
          final id = instance.id;
          final module = modules[instance.serviceType];
          final queue = queues.queue(id);
          final released = of(upcoming, id);
          final imported = of(imports, id);
          final overview =
              scope?.instance(id)?.capability(CapabilityKind.request)
                  is RequestOverview;
          final requestBoard = overview
              ? of(ref.watch(requestBoardProvider(id)), id)
              : null;
          final board = requestBoard?.value?.firstOrNull;
          final reads = scope
              ?.instance(id)
              ?.capabilities
              .contains(CapabilityKind.indexerSearch);
          final boards = reads == true
              ? of(ref.watch(indexerBoardProvider(id)), id)
              : null;
          final day = reads == true
              ? of(ref.watch(lastDayProvider(id)), id)
              : null;
          final torrents =
              scope?.instance(id)?.capability(CapabilityKind.downloadProgress)
                  is TorrentClientOverview
              ? of(ref.watch(clientBoardProvider(id)), id)
              : null;
          final client = torrents?.value?.firstOrNull;
          final failures = [
            ?queue?.failure,
            ?released?.failure,
            ?imported?.failure,
            ?boards?.failure,
            ?day?.failure,
            ?torrents?.failure,
            ?requestBoard?.failure,
          ];
          final unread = <TileCounterKind>{
            if (queue != null && queue.items == null && queue.failure != null)
              TileCounterKind.downloading,
            if (imported != null &&
                imported.value == null &&
                imported.failure != null)
              TileCounterKind.newToday,
            if (released != null &&
                released.value == null &&
                released.failure != null)
              TileCounterKind.upcoming,
            if (boards != null &&
                boards.value == null &&
                boards.failure != null) ...[
              TileCounterKind.indexersOn,
              TileCounterKind.indexersOff,
            ],
            if (day != null && day.value == null && day.failure != null) ...[
              TileCounterKind.queries,
              TileCounterKind.grabs,
            ],
            if (requestBoard != null &&
                requestBoard.value == null &&
                requestBoard.failure != null) ...[
              TileCounterKind.requestsProcessing,
              TileCounterKind.requestsAvailable,
            ],
            if (torrents != null &&
                torrents.value == null &&
                torrents.failure != null) ...[
              TileCounterKind.downloading,
              TileCounterKind.torrentsCompleted,
              TileCounterKind.downSpeed,
              TileCounterKind.upSpeed,
            ],
          };
          final counts = boards?.value == null
              ? null
              : IndexerCounts.of(boards!.value!, now);
          final dayCounts = day?.value == null
              ? null
              : DayCounts.of(day!.value!);
          return ServiceTileInfo(
            instance: instance,
            module: module,
            status: module == null
                ? TileStatus.unsupported
                : _status(
                    instance,
                    scope?.instance(id)?.connection,
                    failure: failures.firstOrNull,
                  ),
            counters: <TileCounter>[
              if (queue != null) ...queueCounters(queue.items),
              if (torrents != null) ...[
                (kind: TileCounterKind.downloading, count: client?.downloading),
                if (client == null || client.completed > 0)
                  (
                    kind: TileCounterKind.torrentsCompleted,
                    count: client?.completed,
                  ),
                (kind: TileCounterKind.downSpeed, count: client?.downSpeed),
                (kind: TileCounterKind.upSpeed, count: client?.upSpeed),
              ],
              if (imported != null)
                (kind: TileCounterKind.newToday, count: imported.value?.length),
              if (released != null)
                (
                  kind: TileCounterKind.upcoming,
                  count: released.value
                      ?.where((event) => !event.date.isBefore(today))
                      .length,
                ),
              if (requestBoard != null) ...[
                (
                  kind: TileCounterKind.requestsProcessing,
                  count: board?.counts.processing,
                ),
                (
                  kind: TileCounterKind.requestsAvailable,
                  count: board?.counts.available,
                ),
              ],
              if (boards != null) ...[
                (kind: TileCounterKind.indexersOn, count: counts?.on),
                (kind: TileCounterKind.indexersOff, count: counts?.off),
              ],
              if (day != null) ...[
                (kind: TileCounterKind.queries, count: dayCounts?.queries),
                (kind: TileCounterKind.grabs, count: dayCounts?.grabs),
              ],
            ].where((counter) => !unread.contains(counter.kind)).toList(),
          );
        }(),
  ];
}

TileStatus _status(
  Instance instance,
  InstanceConnection? connection, {
  ServiceFailure? failure,
}) {
  if (instance.authFailed) return TileStatus.signedOut;
  return switch (connection) {
    ConnectionOffline(failure: AuthFailed() || PermissionDenied()) =>
      TileStatus.signedOut,
    ConnectionOffline(failure: UnsupportedVersion()) => TileStatus.unsupported,
    ConnectionOffline() => TileStatus.unreachable,
    ConnectionProbing() => TileStatus.checking,
    ConnectionUnknown() || null => TileStatus.notChecked,
    ConnectionOnline()
        when failure is AuthFailed || failure is PermissionDenied =>
      TileStatus.signedOut,
    ConnectionOnline() => TileStatus.ready,
  };
}

List<TileCounter> queueCounters(List<QueueItem>? items) {
  if (items == null) {
    return const [(kind: TileCounterKind.downloading, count: null)];
  }
  final tally = QueueTally.of(items);
  return [
    if (tally.downloading > 0)
      (kind: TileCounterKind.downloading, count: tally.downloading),
  ];
}
