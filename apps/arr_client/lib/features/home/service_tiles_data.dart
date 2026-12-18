library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../activity/queue/queue_controller.dart';
import '../activity/queue/seen_alerts_controller.dart';
import '../calendar/calendar_data.dart';
import '../calendar/service_answer.dart';
import '../calendar/today.dart';
import 'dashboard/client_board_data.dart';
import 'dashboard/indexer_board_data.dart';
import 'dashboard/missing_board_data.dart';
import 'dashboard/request_board_data.dart';
import 'dashboard/subtitle_board_data.dart';
import 'home_data.dart';
import 'requests_data.dart';

enum TileStatus {
  connected,
  warning,
  problem,
  unauthorised,
  checking,
  notChecked,
  unsupported,
}

enum TileCounterKind {
  downloading,
  queueWaiting,
  queueAttentionWarning,
  queueAttentionError,
  queueSeen,
  newToday,
  upcoming,
  pendingRequests,
  requestsProcessing,
  requestsAvailable,
  requestsDeclined,
  requestsFailed,
  openIssues,
  ownOpenIssues,
  problems,
  indexersOn,
  indexersPaused,
  indexersOff,
  queries,
  grabs,
  wantedMovies,
  wantedEpisodes,
  providersThrottled,
  providersFailing,
  missing,
  torrentsCompleted,
  torrentsStalled,
  torrentsPaused,
  torrentsErrored,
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

List<ServiceTileInfo> serviceTiles(WidgetRef ref, List<Instance> instances) {
  final scope = ref.watch(scopeProvider);
  final modules = ref.watch(appServicesProvider).modules;
  final today = ref.watch(todayProvider);
  final queues = ref.watch(queueProvider);
  final seenAlerts = ref.watch(seenAlertsProvider);
  final upcoming = ref.watch(calendarEventsProvider(upcomingRange(today)));
  final imports = ref.watch(importedOnProvider(today));
  final health = ref.watch(healthProvider);
  final requests = ref.watch(homeRequestsProvider(HomeRequests.pending));

  final now = ref.read(clockProvider)();

  ServiceAnswer<T>? of<T>(ServiceAnswers<T>? answers, String id) =>
      answers?.where((answer) => answer.instanceId == id).firstOrNull;

  return [
    for (final instance in instances)
      if (instance.enabled)
        () {
          final id = instance.id;
          final module = modules[instance.serviceType];
          final issues = of(health, id);
          final problems = issues?.value
              ?.where(
                (issue) =>
                    issue.level == HealthLevel.error ||
                    issue.level == HealthLevel.warning,
              )
              .length;
          final hasError =
              issues?.value?.any((issue) => issue.level == HealthLevel.error) ??
              false;
          final hasWarning =
              issues?.value?.any(
                (issue) => issue.level == HealthLevel.warning,
              ) ??
              false;
          final queue = queues.queue(id);
          final released = of(upcoming, id);
          final imported = of(imports, id);
          final overview =
              scope?.instance(id)?.capability(CapabilityKind.request)
                  is RequestOverview;
          final pending = overview ? null : of(requests, id);
          final requestBoard = overview
              ? of(ref.watch(requestBoardProvider(id)), id)
              : null;
          final board = requestBoard?.value?.firstOrNull;
          final approves =
              scope
                  ?.instance(id)
                  ?.permissions
                  .contains(ServicePermission.manageRequests) ??
              false;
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
          final reading = scope
              ?.instance(id)
              ?.capability(CapabilityKind.subtitle);
          final subtitles = reading is SubtitleOverview
              ? of(ref.watch(subtitleBoardProvider(id)), id)
              : null;
          final summary = subtitles?.value?.firstOrNull;
          final providerRead = reading is SubtitleOverview
              ? of(ref.watch(subtitleProvidersProvider(id)), id)
              : null;
          if (providerRead != null) ref.watch(nowProvider);
          final providerReadAt = providerRead?.fetchedAt;
          final providers =
              providerRead != null &&
                  providerRead.failure == null &&
                  providerReadAt != null &&
                  now.difference(providerReadAt) < const Duration(minutes: 1)
              ? providerRead.value?.firstOrNull
              : null;
          final missingRead =
              scope?.instance(id)?.capability(CapabilityKind.command)
                  is LibraryCommands
              ? of(ref.watch(missingBoardProvider(id)), id)
              : null;
          final missing = missingRead?.value?.firstOrNull;
          final torrents =
              scope?.instance(id)?.capability(CapabilityKind.downloadProgress)
                  is TorrentClientOverview
              ? of(ref.watch(clientBoardProvider(id)), id)
              : null;
          final client = torrents?.value?.firstOrNull;
          final others =
              queue != null ||
              torrents != null ||
              requestBoard != null ||
              released != null ||
              imported != null ||
              boards != null ||
              day != null ||
              subtitles != null;
          final failures = [
            ?queue?.failure,
            ?released?.failure,
            ?imported?.failure,
            ?issues?.failure,
            ?pending?.failure,
            ?boards?.failure,
            ?day?.failure,
            ?subtitles?.failure,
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
            if (pending != null &&
                pending.value == null &&
                pending.failure != null)
              TileCounterKind.pendingRequests,
            if (issues != null &&
                issues.value == null &&
                issues.failure != null)
              TileCounterKind.problems,
            if (boards != null &&
                boards.value == null &&
                boards.failure != null) ...[
              TileCounterKind.indexersOn,
              TileCounterKind.indexersPaused,
              TileCounterKind.indexersOff,
            ],
            if (day != null && day.value == null && day.failure != null) ...[
              TileCounterKind.queries,
              TileCounterKind.grabs,
            ],
            if (subtitles != null &&
                subtitles.value == null &&
                subtitles.failure != null) ...[
              TileCounterKind.wantedMovies,
              TileCounterKind.wantedEpisodes,
            ],
            if (missingRead != null &&
                missingRead.value == null &&
                missingRead.failure != null)
              TileCounterKind.missing,
            if (requestBoard != null &&
                requestBoard.value == null &&
                requestBoard.failure != null) ...[
              TileCounterKind.pendingRequests,
              TileCounterKind.requestsProcessing,
              TileCounterKind.requestsAvailable,
              TileCounterKind.requestsDeclined,
              TileCounterKind.requestsFailed,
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
                    hasError: hasError,
                    hasWarning:
                        hasWarning ||
                        (approves && (board?.counts.pending ?? 0) > 0),
                    failure: failures.firstOrNull,
                  ),
            counters: <TileCounter>[
              if (queue != null) ...queueCounters(queue.items, id, seenAlerts),
              if (torrents != null) ...[
                (kind: TileCounterKind.downloading, count: client?.downloading),
                if (client == null || client.completed > 0)
                  (
                    kind: TileCounterKind.torrentsCompleted,
                    count: client?.completed,
                  ),
                if (client != null && client.stalled > 0)
                  (
                    kind: TileCounterKind.torrentsStalled,
                    count: client.stalled,
                  ),
                if (client != null && client.paused > 0)
                  (kind: TileCounterKind.torrentsPaused, count: client.paused),
                if (client != null && client.errored > 0)
                  (
                    kind: TileCounterKind.torrentsErrored,
                    count: client.errored,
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
              if (pending != null)
                (
                  kind: TileCounterKind.pendingRequests,
                  count: pending.value?.length,
                ),
              if (requestBoard != null) ...[
                if (board == null || board.counts.pending > 0)
                  (
                    kind: TileCounterKind.pendingRequests,
                    count: board?.counts.pending,
                  ),
                (
                  kind: TileCounterKind.requestsProcessing,
                  count: board?.counts.processing,
                ),
                (
                  kind: TileCounterKind.requestsAvailable,
                  count: board?.counts.available,
                ),
                if (board != null && board.counts.declined > 0)
                  (
                    kind: TileCounterKind.requestsDeclined,
                    count: board.counts.declined,
                  ),
                if (board != null && board.counts.failed > 0)
                  (
                    kind: TileCounterKind.requestsFailed,
                    count: board.counts.failed,
                  ),
                if (board?.issues case final issues? when issues.open > 0)
                  (
                    kind: issues.scope == RequestScope.everyone
                        ? TileCounterKind.openIssues
                        : TileCounterKind.ownOpenIssues,
                    count: issues.open,
                  ),
              ],
              if (boards != null) ...[
                (kind: TileCounterKind.indexersOn, count: counts?.on),
                (kind: TileCounterKind.indexersPaused, count: counts?.paused),
                (kind: TileCounterKind.indexersOff, count: counts?.off),
              ],
              if (day != null) ...[
                (kind: TileCounterKind.queries, count: dayCounts?.queries),
                (kind: TileCounterKind.grabs, count: dayCounts?.grabs),
              ],
              if (subtitles != null) ...[
                if (summary == null || summary.wantedMovies != null)
                  (
                    kind: TileCounterKind.wantedMovies,
                    count: summary?.wantedMovies,
                  ),
                if (summary == null || summary.wantedEpisodes != null)
                  (
                    kind: TileCounterKind.wantedEpisodes,
                    count: summary?.wantedEpisodes,
                  ),
                if (providers != null && providers.failing > 0)
                  (
                    kind: TileCounterKind.providersFailing,
                    count: providers.failing,
                  ),
                if (providers != null && providers.throttled > 0)
                  (
                    kind: TileCounterKind.providersThrottled,
                    count: providers.throttled,
                  ),
              ],
              if (missingRead != null && (missing == null || missing > 0))
                (kind: TileCounterKind.missing, count: missing),
              if (issues != null && (!others || (problems ?? 0) > 0))
                (kind: TileCounterKind.problems, count: problems),
            ].where((counter) => !unread.contains(counter.kind)).toList(),
          );
        }(),
  ];
}

TileStatus _status(
  Instance instance,
  InstanceConnection? connection, {
  required bool hasError,
  required bool hasWarning,
  ServiceFailure? failure,
}) {
  if (instance.authFailed) return TileStatus.unauthorised;
  return switch (connection) {
    ConnectionOffline(failure: AuthFailed() || PermissionDenied()) =>
      TileStatus.unauthorised,
    ConnectionOffline() => TileStatus.problem,
    ConnectionProbing() => TileStatus.checking,
    ConnectionUnknown() || null => TileStatus.notChecked,
    ConnectionOnline()
        when failure is AuthFailed || failure is PermissionDenied =>
      TileStatus.unauthorised,
    ConnectionOnline() when hasError || failure != null => TileStatus.problem,
    ConnectionOnline() when hasWarning => TileStatus.warning,
    ConnectionOnline() => TileStatus.connected,
  };
}

List<TileCounter> queueCounters(
  List<QueueItem>? items,
  String instanceId,
  Set<AlertMark> seen,
) {
  if (items == null) {
    return const [(kind: TileCounterKind.downloading, count: null)];
  }
  final tally = QueueTally.of(items, instanceId: instanceId, seen: seen);
  return [
    if (tally.downloading > 0)
      (kind: TileCounterKind.downloading, count: tally.downloading),
    if (tally.attention > 0)
      (
        kind: tally.errors > 0
            ? TileCounterKind.queueAttentionError
            : TileCounterKind.queueAttentionWarning,
        count: tally.attention,
      ),
    if (tally.waiting > 0)
      (kind: TileCounterKind.queueWaiting, count: tally.waiting),
    if (tally.seen > 0) (kind: TileCounterKind.queueSeen, count: tally.seen),
  ];
}
