import 'package:drift/drift.dart';

import '../logging/log_level.dart';
import '../logging/logger.dart';
import '../models/availability.dart';
import '../models/health_level.dart';
import '../models/history_event.dart';
import '../models/history_event_type.dart';
import '../models/media_kind.dart';
import '../models/media_request.dart';
import '../models/queue_effect.dart';
import '../models/queue_item.dart';
import '../models/queue_severity.dart';
import '../models/request_status.dart';
import '../models/result_page.dart';
import '../module/capabilities/health_provider.dart';
import '../module/capabilities/history_provider.dart';
import '../module/capabilities/system_reports.dart';
import '../module/capability_kind.dart';
import '../module/result.dart';
import '../module/service_result.dart';
import '../preferences/preferences_repository.dart';
import '../registry/active_instance.dart';
import '../registry/profile_scope.dart';
import '../storage/database.dart';
import 'event_marker.dart';
import 'notice.dart';
import 'notification_event_type.dart';

class NotificationEngine {
  NotificationEngine({required this._database, required this._log});

  final AppDatabase _database;
  final Logger _log;

  static const _mostNotices = 5;

  static const _sinceMargin = Duration(seconds: 1);

  Set<NotificationEventType> offered(ActiveInstance instance) {
    final kinds = instance.capabilities;
    final requests = kinds.contains(CapabilityKind.request);
    final history = kinds.contains(CapabilityKind.history);
    return {
      for (final type in NotificationEventType.values)
        if (switch (type) {
          NotificationEventType.imported => history,
          NotificationEventType.downloadProblem =>
            history || kinds.contains(CapabilityKind.queue),
          NotificationEventType.healthIssue =>
            kinds.contains(CapabilityKind.health) &&
                switch (instance.capability(CapabilityKind.health)) {
                  null => true,
                  final SystemReports reports =>
                    reports is! WithoutHealthAlerts,
                  _ => false,
                },
          NotificationEventType.pendingRequest ||
          NotificationEventType.ownRequestUpdate ||
          NotificationEventType.failedRequest => requests,
        })
          type,
    };
  }

  Future<Set<NotificationEventType>> subscribed(String instanceId) async {
    final rows =
        await (_database.select(_database.notificationSubscriptions)..where(
              (row) =>
                  row.instanceId.equals(instanceId) & row.enabled.equals(true),
            ))
            .get();
    final names = {for (final row in rows) row.eventType};
    return {
      for (final type in NotificationEventType.values)
        if (names.contains(type.name)) type,
    };
  }

  Stream<Map<String, Set<NotificationEventType>>> watchSubscriptions() {
    final query = _database.select(_database.notificationSubscriptions)
      ..where((row) => row.enabled.equals(true));
    return query.watch().map((rows) {
      final types = NotificationEventType.values.asNameMap();
      final subscriptions = <String, Set<NotificationEventType>>{};
      for (final row in rows) {
        if (types[row.eventType] case final type?) {
          (subscriptions[row.instanceId] ??= {}).add(type);
        }
      }
      return subscriptions;
    });
  }

  Stream<bool> watchAnyToCheck() {
    final subscriptions = _database.notificationSubscriptions;
    final instances = _database.instances;
    final preferences = _database.appPreferences;
    final query =
        _database.select(subscriptions).join([
            innerJoin(
              instances,
              instances.id.equalsExp(subscriptions.instanceId),
              useColumns: false,
            ),
            innerJoin(
              preferences,
              preferences.activeProfileId.equalsExp(instances.profileId),
              useColumns: false,
            ),
          ])
          ..where(
            subscriptions.enabled.equals(true) & instances.enabled.equals(true),
          )
          ..limit(1);
    return query.watch().map((rows) => rows.isNotEmpty).distinct();
  }

  Future<void> subscribe(
    ActiveInstance instance,
    NotificationEventType type,
  ) async {
    await _setEnabled(instance.instance.id, type, enabled: true);
    await _baseline(instance, type, _Requests(this, instance));
  }

  Future<void> unsubscribe(String instanceId, NotificationEventType type) =>
      _setEnabled(instanceId, type, enabled: false);

  Future<void> initialise(Iterable<ActiveInstance> instances) async {
    final all = instances.toList();
    final ids = [for (final instance in all) instance.instance.id];
    await (_database.delete(
      _database.eventMarkers,
    )..where((row) => row.instanceId.isIn(ids))).go();
    await Future.wait([for (final instance in all) _initialiseOne(instance)]);
  }

  Future<List<Notice>> check(ProfileScope scope) async {
    final found = await Future.wait([
      for (final instance in scope.instances) _check(scope, instance),
    ]);
    if (!await _isStillActive(scope)) return const [];
    return [for (final notices in found) ...notices];
  }

  Future<bool> _isStillActive(ProfileScope scope) async {
    try {
      return await _database.transaction(() => _isActive(scope));
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      return scope.isCurrent;
    }
  }

  Future<void> _initialiseOne(ActiveInstance instance) async {
    try {
      final requests = _Requests(this, instance);
      await Future.wait([
        for (final type in await subscribed(instance.instance.id))
          _baseline(instance, type, requests),
      ]);
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  Future<void> _baseline(
    ActiveInstance instance,
    NotificationEventType type,
    _Requests requests,
  ) async {
    try {
      if (await _marker(instance.instance.id, type) != null) return;
      final step = await _step(instance, type, null, requests);
      if (step != null) await _store(instance, type, null, step.marker);
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  Future<List<Notice>> _check(
    ProfileScope scope,
    ActiveInstance instance,
  ) async {
    final id = instance.instance.id;
    var notices = <Notice>[];
    try {
      final requests = _Requests(this, instance);
      final found = await Future.wait([
        for (final type in await subscribed(id))
          _checkType(scope, instance, type, requests),
      ]);
      notices = [for (final some in found) ...some];
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
    return notices.length > _mostNotices
        ? [
            SummaryNotice(
              instanceId: id,
              count: notices.length,
              troubleOnly: notices.every(
                (notice) =>
                    notice is DownloadProblemNotice ||
                    notice is HealthNotice ||
                    notice is FailedRequestNotice,
              ),
            ),
          ]
        : notices;
  }

  Future<List<Notice>> _checkType(
    ProfileScope scope,
    ActiveInstance instance,
    NotificationEventType type,
    _Requests requests,
  ) async {
    try {
      final marker = await _marker(instance.instance.id, type);
      final step = await _step(instance, type, marker, requests);
      if (step != null &&
          await _store(instance, type, marker, step.marker, scope: scope)) {
        return step.notices;
      }
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
    return const [];
  }

  Future<_Step?> _step(
    ActiveInstance instance,
    NotificationEventType type,
    EventMarkerRow? marker,
    _Requests requests,
  ) => switch (type) {
    NotificationEventType.imported => _imported(instance, marker),
    NotificationEventType.downloadProblem => _downloads(instance, marker),
    NotificationEventType.healthIssue => _health(instance, marker),
    NotificationEventType.pendingRequest => _pending(
      instance,
      marker,
      requests,
    ),
    NotificationEventType.ownRequestUpdate => _own(instance, marker, requests),
    NotificationEventType.failedRequest => _failed(instance, marker),
  };

  Future<_Step?> _imported(
    ActiveInstance instance,
    EventMarkerRow? marker,
  ) async {
    final history = instance.capability(CapabilityKind.history);
    if (history == null) return null;
    final cursor = decodeCursor(marker?.lastSeenCursor);
    final events = await _events(history, marker, cursor);
    if (events == null) return null;
    return _Step(
      _newMarker(
        instance,
        NotificationEventType.imported,
        cursor: advanceCursor(cursor, events),
      ),
      [
        if (marker != null)
          for (final event in events)
            if (event.eventType == HistoryEventType.imported)
              ImportedNotice(instanceId: instance.instance.id, event: event),
      ],
    );
  }

  Future<_Step?> _downloads(
    ActiveInstance instance,
    EventMarkerRow? marker,
  ) async {
    final queue = instance.capability(CapabilityKind.queue);
    final history = instance.capability(CapabilityKind.history);
    if (queue == null && history == null) return null;
    final cursor = decodeCursor(marker?.lastSeenCursor);

    final items = queue == null ? <QueueItem>[] : await _read(queue.queue);
    final events = history == null
        ? <HistoryEvent>[]
        : await _events(history, marker, cursor);
    final complete = items != null && events != null;
    if (marker == null ? !complete : items == null && events == null) {
      return null;
    }

    final id = instance.instance.id;
    final found = <String, (ConditionSeverity, Notice)>{};
    for (final item in items ?? const <QueueItem>[]) {
      if (QueueEffect.of(item) != QueueEffect.needsAttention) continue;
      final severity = QueueEffect.severityOf(item) == QueueSeverity.error
          ? ConditionSeverity.error
          : ConditionSeverity.warning;
      final key = item.downloadId == null
          ? 'queue:${item.id}'
          : 'download:${item.downloadId}';
      if (!severity.risesFrom(found[key]?.$1)) continue;
      found[key] = (
        severity,
        DownloadProblemNotice(
          instanceId: id,
          title: item.title,
          subject: item.movie?.label ?? item.book?.label,
          queueId: item.id,
          itemRef: item.itemRef,
          downloadId: item.downloadId,
        ),
      );
    }
    if (marker != null) {
      for (final event in events ?? const <HistoryEvent>[]) {
        if (event.eventType != HistoryEventType.failed) continue;
        final key = event.downloadId == null
            ? 'event:${event.id}'
            : 'download:${event.downloadId}';
        found[key] = (
          ConditionSeverity.error,
          found[key]?.$2 ??
              DownloadProblemNotice(
                instanceId: id,
                title: event.sourceTitle,
                subject: _subjectOf(event),
                itemRef: event.itemRef,
                downloadId: event.downloadId,
              ),
        );
      }
    }

    final before = _openKeys(marker);
    return _Step(
      _newMarker(
        instance,
        NotificationEventType.downloadProblem,
        cursor: advanceCursor(cursor, events ?? const []),
        openKeys: {
          if (!complete) ...before,
          for (final MapEntry(:key, :value) in found.entries) key: value.$1,
        },
      ),
      marker == null ? const [] : _risen(found, before),
    );
  }

  Future<_Step?> _health(
    ActiveInstance instance,
    EventMarkerRow? marker,
  ) async {
    final health = instance.capability(CapabilityKind.health);
    if (health == null) return null;
    final issues = await _read(health.health);
    if (issues == null) return null;

    final found = <String, (ConditionSeverity, Notice)>{};
    for (final issue in issues) {
      final severity = switch (issue.level) {
        HealthLevel.warning => ConditionSeverity.warning,
        HealthLevel.error => ConditionSeverity.error,
        HealthLevel.notice || HealthLevel.unknown => null,
      };
      if (severity == null) continue;
      final key = '${issue.source.length}:${issue.source}${issue.message}';
      if (!severity.risesFrom(found[key]?.$1)) continue;
      found[key] = (
        severity,
        HealthNotice(instanceId: instance.instance.id, issue: issue),
      );
    }

    return _Step(
      _newMarker(
        instance,
        NotificationEventType.healthIssue,
        openKeys: {
          for (final MapEntry(:key, :value) in found.entries) key: value.$1,
        },
      ),
      marker == null ? const [] : _risen(found, _openKeys(marker)),
    );
  }

  Future<_Step?> _pending(
    ActiveInstance instance,
    EventMarkerRow? marker,
    _Requests requests,
  ) async {
    final list = await requests.list;
    if (list == null) return null;
    final before = _snapshot(marker);
    return _Step(
      _snapshotMarker(
        instance,
        NotificationEventType.pendingRequest,
        before,
        list,
      ),
      [
        if (marker != null)
          for (final request in list)
            if (request.status == RequestStatus.pending &&
                !before.containsKey(request.id))
              PendingRequestNotice(
                instanceId: instance.instance.id,
                request: request,
              ),
      ],
    );
  }

  Future<_Step?> _own(
    ActiveInstance instance,
    EventMarkerRow? marker,
    _Requests requests,
  ) async {
    final provider = instance.capability(CapabilityKind.request);
    if (provider == null) return null;
    final list = await requests.list;
    if (list == null) return null;
    final before = _snapshot(marker);
    final changed = [
      if (marker != null)
        for (final request in list)
          if (_change(before[request.id], request) case final change?)
            (request: request, change: change),
    ];
    var own = const <({MediaRequest request, RequestChange change})>[];
    if (changed.isNotEmpty) {
      final user = await _read(provider.session);
      if (user == null) return null;
      own = [
        for (final news in changed)
          if (news.request.requestedBy.id == user.id) news,
      ];
    }
    return _Step(
      _snapshotMarker(
        instance,
        NotificationEventType.ownRequestUpdate,
        before,
        list,
      ),
      [
        for (final (:request, :change) in own)
          OwnRequestNotice(
            instanceId: instance.instance.id,
            request: request,
            change: change,
          ),
      ],
    );
  }

  Future<_Step?> _failed(
    ActiveInstance instance,
    EventMarkerRow? marker,
  ) async {
    final provider = instance.capability(CapabilityKind.request);
    if (provider == null) return null;
    final list = await _allPages(
      (page) => provider.list(page: page, failedOnly: true),
    );
    if (list == null) return null;
    final found = <String, (ConditionSeverity, Notice)>{};
    for (final request in list) {
      if (request.status != RequestStatus.failed) continue;
      final stamp = request.updatedAt?.toUtc().toIso8601String() ?? '';
      found['${request.id}:$stamp'] = (
        ConditionSeverity.error,
        FailedRequestNotice(instanceId: instance.instance.id, request: request),
      );
    }
    return _Step(
      _newMarker(
        instance,
        NotificationEventType.failedRequest,
        openKeys: {
          for (final MapEntry(:key, :value) in found.entries) key: value.$1,
        },
      ),
      marker == null ? const [] : _risen(found, _openKeys(marker)),
    );
  }

  static RequestChange? _change(RequestState? before, MediaRequest now) {
    final decided = now.status != before?.status;
    if (decided && now.status == RequestStatus.declined) {
      return RequestChange.declined;
    }
    final arrived = before == null
        ? now.status == RequestStatus.completed ||
              now.status == RequestStatus.approved &&
                  now.availability == Availability.available
        : now.availability != before.availability;
    if (arrived && now.availability == Availability.available) {
      return RequestChange.available;
    }
    if (decided &&
        now.status == RequestStatus.completed &&
        now.availability == Availability.partial &&
        before?.availability != Availability.available) {
      return RequestChange.completed;
    }
    if (arrived &&
        now.availability == Availability.partial &&
        before?.availability != Availability.available) {
      return RequestChange.partlyAvailable;
    }
    return decided && now.status == RequestStatus.approved
        ? RequestChange.approved
        : null;
  }

  static List<Notice> _risen(
    Map<String, (ConditionSeverity, Notice)> found,
    Map<String, ConditionSeverity> before,
  ) => [
    for (final MapEntry(:key, value: (severity, notice)) in found.entries)
      if (severity.risesFrom(before[key])) notice,
  ];

  static Map<String, ConditionSeverity> _openKeys(EventMarkerRow? marker) =>
      marker == null ? const {} : decodeOpenKeys(marker.openKeys);

  static Map<int, RequestState> _snapshot(EventMarkerRow? marker) =>
      marker == null ? const {} : decodeSnapshot(marker.requestSnapshot);

  Future<List<HistoryEvent>?> _events(
    HistoryProvider history,
    EventMarkerRow? marker,
    HistoryCursor? cursor,
  ) async {
    final List<HistoryEvent>? events;
    if (cursor != null) {
      final since = await _read(
        () => history.eventsSince(cursor.date.subtract(_sinceMargin)),
      );
      events = since?.where((event) => event.id > cursor.id).toList();
    } else if (marker == null) {
      events = (await _read(history.history))?.items.toList();
    } else {
      final all = await _allPages((page) => history.history(page: page));
      events = all == null
          ? null
          : {for (final event in all) event.id: event}.values.toList();
    }
    return events?..sort((a, b) => a.id.compareTo(b.id));
  }

  Future<List<T>?> _allPages<T>(
    ServiceResult<ResultPage<T>> Function(int page) read,
  ) async {
    final all = <T>[];
    for (var page = 1; ; page++) {
      final answer = await _read(() => read(page));
      if (answer == null) return null;
      all.addAll(answer.items);
      if (!answer.hasMore || answer.items.isEmpty) return all;
    }
  }

  Future<T?> _read<T>(ServiceResult<T> Function() read) async {
    try {
      return switch (await read()) {
        Ok(:final value) => value,
        Err() => null,
      };
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      return null;
    }
  }

  Future<void> _setEnabled(
    String instanceId,
    NotificationEventType type, {
    required bool enabled,
  }) => _database.transaction(() async {
    await _database
        .into(_database.notificationSubscriptions)
        .insertOnConflictUpdate(
          NotificationSubscriptionsCompanion.insert(
            instanceId: instanceId,
            eventType: type.name,
            enabled: Value(enabled),
          ),
        );
    await (_database.delete(_database.eventMarkers)..where(
          (row) =>
              row.instanceId.equals(instanceId) &
              row.eventType.equals(type.name),
        ))
        .go();
  });

  Future<EventMarkerRow?> _marker(
    String instanceId,
    NotificationEventType type,
  ) =>
      (_database.select(_database.eventMarkers)..where(
            (row) =>
                row.instanceId.equals(instanceId) &
                row.eventType.equals(type.name),
          ))
          .getSingleOrNull();

  Future<bool> _store(
    ActiveInstance instance,
    NotificationEventType type,
    EventMarkerRow? expected,
    EventMarkerRow next, {
    ProfileScope? scope,
  }) => _database.transaction(() async {
    final id = instance.instance.id;
    if (!(await subscribed(id)).contains(type)) return false;
    if (scope != null) {
      if (!instance.isCurrent || !await _isActive(scope)) return false;
      final saved = await (_database.select(
        _database.instances,
      )..where((row) => row.id.equals(id))).getSingle();
      if (!saved.enabled) return false;
    }
    if (await _marker(id, type) != expected) return false;
    await _database.into(_database.eventMarkers).insertOnConflictUpdate(next);
    return true;
  });

  Future<bool> _isActive(ProfileScope scope) async {
    final preferences = await PreferencesRepository(_database).read();
    return scope.isCurrent && preferences.activeProfileId == scope.profileId;
  }

  static EventMarkerRow _newMarker(
    ActiveInstance instance,
    NotificationEventType type, {
    HistoryCursor? cursor,
    Map<String, ConditionSeverity> openKeys = const {},
    Map<int, RequestState> snapshot = const {},
  }) => EventMarkerRow(
    instanceId: instance.instance.id,
    eventType: type.name,
    lastSeenCursor: encodeCursor(cursor),
    openKeys: encodeOpenKeys(openKeys),
    requestSnapshot: encodeSnapshot(snapshot),
  );

  static EventMarkerRow _snapshotMarker(
    ActiveInstance instance,
    NotificationEventType type,
    Map<int, RequestState> before,
    List<MediaRequest> list,
  ) => _newMarker(
    instance,
    type,
    snapshot: {
      ...before,
      for (final request in list)
        request.id: _toKeep(before[request.id], requestState(request)),
    },
  );

  static RequestState _toKeep(RequestState? before, RequestState now) {
    int there(Availability availability) => switch (availability) {
      Availability.available => 2,
      Availability.partial => 1,
      _ => 0,
    };
    return before != null &&
            now.status == RequestStatus.completed &&
            there(before.availability) > there(now.availability) &&
            (before.status == RequestStatus.completed ||
                before.availability == Availability.available)
        ? (status: now.status, availability: before.availability)
        : now;
  }

  void _report(Object error, StackTrace stackTrace) => _log.log(
    LogLevel.error,
    'A background check failed (${error.runtimeType})',
    stackTrace: stackTrace,
  );
}

final class _Step {
  _Step(this.marker, this.notices);

  final EventMarkerRow marker;
  final List<Notice> notices;
}

final class _Requests {
  _Requests(this._engine, this._instance);

  final NotificationEngine _engine;
  final ActiveInstance _instance;

  late final Future<List<MediaRequest>?> list = _read();

  Future<List<MediaRequest>?> _read() async {
    final provider = _instance.capability(CapabilityKind.request);
    if (provider == null) return null;
    final all = await _engine._allPages((page) => provider.list(page: page));
    if (all == null) return null;
    return {for (final request in all) request.id: request}.values.toList();
  }
}

String? _subjectOf(HistoryEvent event) =>
    (event.itemRef?.kind == MediaKind.movie ||
            event.itemRef?.kind == MediaKind.book) &&
        (event.seriesTitle ?? '').isNotEmpty
    ? event.seriesTitle
    : null;
