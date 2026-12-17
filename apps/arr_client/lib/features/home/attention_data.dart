library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../activity/queue/queue_controller.dart';
import '../activity/queue/seen_alerts_controller.dart';
import '../calendar/service_answer.dart';
import 'dashboard/client_board_data.dart';
import 'dashboard/request_board_data.dart';
import 'home_data.dart';
import 'requests_data.dart';

enum AttentionSeverity { error, warning }

enum AttentionKind {
  signedOut,
  unreachable,
  healthErrors,
  torrentErrors,
  queue,
  notRead,
  healthWarnings,
  requests,
}

enum AttentionTarget { servicePage, signIn, queue, requests }

enum AttentionLink { online, offline, signedOut, checking }

final class AttentionInput {
  const AttentionInput({
    required this.instanceId,
    required this.name,
    this.link = AttentionLink.online,
    this.loading = false,
    this.readFailed = false,
    this.healthErrors = 0,
    this.healthWarnings = 0,
    this.queueErrors = 0,
    this.queueWarnings = 0,
    this.pendingRequests = 0,
    this.requestsLocation,
    this.erroredTorrents = 0,
    this.readAt,
  });

  final String instanceId;
  final String name;
  final AttentionLink link;
  final bool loading;
  final bool readFailed;
  final int healthErrors;
  final int healthWarnings;
  final int queueErrors;
  final int queueWarnings;
  final int pendingRequests;
  final String? requestsLocation;
  final int erroredTorrents;
  final DateTime? readAt;
}

final class AttentionRow {
  const AttentionRow({
    required this.kind,
    required this.severity,
    required this.target,
    required this.names,
    required this.count,
    this.instanceId,
    this.location,
  });

  final AttentionKind kind;
  final AttentionSeverity severity;
  final AttentionTarget target;
  final List<String> names;
  final int count;
  final String? instanceId;
  final String? location;
}

final class AttentionReport {
  const AttentionReport({
    required this.rows,
    required this.settled,
    required this.considered,
    this.readAt,
  });

  final List<AttentionRow> rows;
  final bool settled;
  final int considered;
  final DateTime? readAt;

  bool get hidden => considered == 0;
  bool get clear => !hidden && settled && rows.isEmpty;
  bool get checking => !hidden && !settled && rows.isEmpty;
}

AttentionReport attentionReport(List<AttentionInput> inputs) {
  final rows = <AttentionRow>[];
  var settled = true;
  DateTime? readAt;
  var queueErrors = 0;
  var queueTotal = 0;
  final queued = <String>[];

  for (final input in inputs) {
    final at = input.readAt;
    if (at != null && (readAt == null || at.isAfter(readAt))) readAt = at;
    if (input.link == AttentionLink.signedOut) {
      rows.add(
        AttentionRow(
          kind: AttentionKind.signedOut,
          severity: AttentionSeverity.error,
          target: AttentionTarget.signIn,
          names: [input.name],
          count: 1,
          instanceId: input.instanceId,
        ),
      );
      continue;
    }
    if (input.link == AttentionLink.offline) {
      rows.add(
        AttentionRow(
          kind: AttentionKind.unreachable,
          severity: AttentionSeverity.error,
          target: AttentionTarget.servicePage,
          names: [input.name],
          count: 1,
          instanceId: input.instanceId,
        ),
      );
      continue;
    }
    if (input.link == AttentionLink.checking || input.loading) settled = false;
    AttentionRow row(
      AttentionKind kind,
      AttentionSeverity severity,
      int count, {
      AttentionTarget target = AttentionTarget.servicePage,
      String? location,
    }) => AttentionRow(
      kind: kind,
      severity: severity,
      target: target,
      names: [input.name],
      count: count,
      instanceId: input.instanceId,
      location: location,
    );
    if (input.readFailed) {
      rows.add(row(AttentionKind.notRead, AttentionSeverity.warning, 1));
    }
    if (input.healthErrors > 0) {
      rows.add(
        row(
          AttentionKind.healthErrors,
          AttentionSeverity.error,
          input.healthErrors,
        ),
      );
    }
    if (input.healthWarnings > 0) {
      rows.add(
        row(
          AttentionKind.healthWarnings,
          AttentionSeverity.warning,
          input.healthWarnings,
        ),
      );
    }
    if (input.erroredTorrents > 0) {
      rows.add(
        row(
          AttentionKind.torrentErrors,
          AttentionSeverity.error,
          input.erroredTorrents,
        ),
      );
    }
    if (input.pendingRequests > 0) {
      final location = input.requestsLocation;
      rows.add(
        row(
          AttentionKind.requests,
          AttentionSeverity.warning,
          input.pendingRequests,
          target: location == null
              ? AttentionTarget.servicePage
              : AttentionTarget.requests,
          location: location,
        ),
      );
    }
    final stuck = input.queueErrors + input.queueWarnings;
    if (stuck > 0) {
      queueTotal += stuck;
      queueErrors += input.queueErrors;
      queued.add(input.name);
    }
  }

  if (queueTotal > 0) {
    rows.add(
      AttentionRow(
        kind: AttentionKind.queue,
        severity: queueErrors > 0
            ? AttentionSeverity.error
            : AttentionSeverity.warning,
        target: AttentionTarget.queue,
        names: (queued..sort(_byName)),
        count: queueTotal,
      ),
    );
  }

  rows.sort(_bySeverity);
  return AttentionReport(
    rows: rows,
    settled: settled,
    considered: inputs.length,
    readAt: readAt,
  );
}

int _byName(String a, String b) {
  final folded = a.toLowerCase().compareTo(b.toLowerCase());
  return folded != 0 ? folded : a.compareTo(b);
}

int _bySeverity(AttentionRow a, AttentionRow b) {
  final severity = a.severity.index - b.severity.index;
  if (severity != 0) return severity;
  final name = _byName(a.names.join(', '), b.names.join(', '));
  if (name != 0) return name;
  final kind = a.kind.index - b.kind.index;
  return kind != 0 ? kind : (a.instanceId ?? '').compareTo(b.instanceId ?? '');
}

List<AttentionInput> attentionInputs(WidgetRef ref, List<Instance> instances) {
  final scope = ref.watch(scopeProvider);
  final modules = ref.watch(appServicesProvider).modules;
  final queues = ref.watch(queueProvider);
  final seen = ref.watch(seenAlertsProvider);
  final health = ref.watch(healthProvider);
  final requests = ref.watch(homeRequestsProvider(HomeRequests.pending));

  ServiceAnswer<T>? of<T>(ServiceAnswers<T>? answers, String id) =>
      answers?.where((answer) => answer.instanceId == id).firstOrNull;

  bool unread<T>(List<T>? value, ServiceFailure? failure) =>
      value == null && failure == null;

  bool auth(ServiceFailure? failure) =>
      failure is AuthFailed || failure is PermissionDenied;

  return [
    for (final instance in instances)
      if (instance.enabled && modules[instance.serviceType] != null)
        () {
          final id = instance.id;
          final active = scope?.instance(id);
          final failures = <ServiceFailure>[];
          var loading = false;

          void note<T>(ServiceAnswer<T>? answer) {
            if (answer == null) return;
            if (answer.failure case final failure?) failures.add(failure);
            if (answer.loading || unread(answer.value, answer.failure)) {
              loading = true;
            }
          }

          final issues = of(health, id);
          note(issues);

          final queue = queues.queue(id);
          if (queue != null) {
            if (queue.failure case final failure?) failures.add(failure);
            if (unread(queue.items, queue.failure) || queue.outdated) {
              loading = true;
            }
          }

          final overview =
              active?.capability(CapabilityKind.request) is RequestOverview;
          final approves =
              active?.permissions.contains(ServicePermission.manageRequests) ??
              false;
          var pending = 0;
          String? requestsLocation;
          if (approves) {
            requestsLocation = active
                ?.capability(CapabilityKind.request)
                ?.requestsRoute()
                .location;
            if (overview) {
              final board = of(ref.watch(requestBoardProvider(id)), id);
              note(board);
              pending = board?.value?.firstOrNull?.counts.pending ?? 0;
            } else {
              final answer = of(requests, id);
              note(answer);
              pending = answer?.value?.length ?? 0;
            }
          }

          var errored = 0;
          if (active?.capability(CapabilityKind.downloadProgress)
              is TorrentClientOverview) {
            final board = of(ref.watch(clientBoardProvider(id)), id);
            note(board);
            errored = board?.value?.firstOrNull?.errored ?? 0;
          }

          final alerts = queue == null || queue.isStale
              ? const QueueTally()
              : QueueTally.of(
                  queue.items ?? const <QueueItem>[],
                  instanceId: id,
                  seen: seen,
                );
          final connection = active?.connection;
          final link = switch (connection) {
            _ when instance.authFailed => AttentionLink.signedOut,
            ConnectionOffline(failure: AuthFailed() || PermissionDenied()) =>
              AttentionLink.signedOut,
            ConnectionOffline() => AttentionLink.offline,
            ConnectionOnline() when failures.any(auth) =>
              AttentionLink.signedOut,
            ConnectionOnline() => AttentionLink.online,
            _ => AttentionLink.checking,
          };

          return AttentionInput(
            instanceId: id,
            name: instance.name,
            link: link,
            loading: loading,
            readFailed: failures.isNotEmpty,
            healthErrors:
                issues?.value
                    ?.where((issue) => issue.level == HealthLevel.error)
                    .length ??
                0,
            healthWarnings:
                issues?.value
                    ?.where((issue) => issue.level == HealthLevel.warning)
                    .length ??
                0,
            queueErrors: alerts.errors,
            queueWarnings: alerts.warnings,
            pendingRequests: pending,
            requestsLocation: requestsLocation,
            erroredTorrents: errored,
            readAt: issues?.fetchedAt,
          );
        }(),
  ];
}
