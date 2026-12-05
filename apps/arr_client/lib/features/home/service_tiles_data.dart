library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../activity/queue/queue_controller.dart';
import '../calendar/calendar_data.dart';
import '../calendar/service_answer.dart';
import '../calendar/today.dart';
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
  newToday,
  upcoming,
  pendingRequests,
  problems,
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
  final upcoming = ref.watch(calendarEventsProvider(upcomingRange(today)));
  final imports = ref.watch(importedOnProvider(today));
  final health = ref.watch(healthProvider);
  final requests = ref.watch(homeRequestsProvider(HomeRequests.pending));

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
          final pending = of(requests, id);
          final others = queue != null || released != null || imported != null;
          final failures = [
            ?queue?.failure,
            ?released?.failure,
            ?imported?.failure,
            ?issues?.failure,
            ?pending?.failure,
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
          };
          return ServiceTileInfo(
            instance: instance,
            module: module,
            status: module == null
                ? TileStatus.unsupported
                : _status(
                    instance,
                    scope?.instance(id)?.connection,
                    hasError: hasError,
                    hasWarning: hasWarning,
                    failure: failures.firstOrNull,
                  ),
            counters: <TileCounter>[
              if (queue != null)
                (kind: TileCounterKind.downloading, count: queue.items?.length),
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
