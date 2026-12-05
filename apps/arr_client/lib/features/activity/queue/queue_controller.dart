library;

import 'dart:async';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleListener, AppLifecycleState, WidgetsBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import 'waiting_release.dart';

const queuePollInterval = Duration(seconds: 4);

const queueMaxPollInterval = Duration(seconds: 30);

final queueProvider = NotifierProvider<QueueController, QueueState>(
  QueueController.new,
);

final class InstanceQueue {
  const InstanceQueue({
    required this.instance,
    this.items,
    this.fetchedAt,
    this.failure,
    this.outdated = false,
    this.busy = const {},
  });

  final ActiveInstance instance;

  final List<QueueItem>? items;

  final DateTime? fetchedAt;

  final ServiceFailure? failure;

  final bool outdated;

  final Set<int> busy;

  bool get isStale => failure != null || outdated;

  QueueItem? item(int id) => items?.where((item) => item.id == id).firstOrNull;

  bool canChange(int id) => !isStale && !busy.contains(id);

  List<QueueItem> goingWith(QueueItem item) {
    final group = queueGroup(item);
    return [
      for (final other in items ?? const <QueueItem>[])
        if (queueGroup(other) == group) other,
    ];
  }
}

final class QueueState {
  const QueueState(this.queues);

  final List<InstanceQueue> queues;

  InstanceQueue? queue(String instanceId) => queues
      .where((queue) => queue.instance.instance.id == instanceId)
      .firstOrNull;
}

final class QueueController extends Notifier<QueueState> {
  final _feeds = <String, _Feed>{};
  var _order = <String>[];
  final _retrying = <String>{};

  var _watchers = 0;

  final _watchersOf = <String, int>{};
  var _foreground = true;
  var _disposed = false;

  @override
  QueueState build() {
    _disposed = false;
    _foreground = _isForeground(WidgetsBinding.instance.lifecycleState);
    final lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        _foreground = _isForeground(state);
        _apply();
      },
    );
    ref.listen(scopeProvider, (_, scope) {
      _reconcile(scope);
      _publish();
    });
    ref.onDispose(() {
      _disposed = true;
      lifecycle.dispose();
      for (final feed in _feeds.values) {
        feed.timer?.cancel();
      }
      _feeds.clear();
      _order = [];
    });
    _reconcile(ref.read(appServicesProvider).registry.scope);
    return _snapshot();
  }

  void Function() watch([String? instanceId]) {
    void count(int change) {
      if (instanceId == null) {
        _watchers += change;
      } else {
        _watchersOf.update(
          instanceId,
          (watchers) => watchers + change,
          ifAbsent: () => change,
        );
      }
    }

    count(1);
    scheduleMicrotask(_apply);
    var released = false;
    return () {
      if (released) return;
      released = true;
      count(-1);
      scheduleMicrotask(_apply);
    };
  }

  Future<void> refresh([String? instanceId]) async {
    if (_disposed) return;
    _reconcile(ref.read(appServicesProvider).registry.scope);
    await Future.wait([
      for (final MapEntry(key: id, value: feed) in _feeds.entries)
        if (instanceId == null || instanceId == id) _read(feed..failures = 0),
    ]);
  }

  Future<void> retry(String instanceId) async {
    final feed = _feeds[instanceId];
    if (feed == null ||
        !(feed.instance.instance.authFailed || feed.failure is AuthFailed)) {
      return refresh(instanceId);
    }
    if (!_retrying.add(instanceId)) return;
    final services = ref.read(appServicesProvider);
    final readsBefore = feed.reads;
    try {
      await services.profiles.retryAuth(instanceId);
      await services.registry.refresh();
      if (_disposed) return;
      _reconcile(services.registry.scope);
      _publish();
      final now = _feeds[instanceId];
      if (now != null &&
          now.reading == null &&
          now.reads == (identical(now, feed) ? readsBefore : 0)) {
        await _read(now..failures = 0);
      }
    } catch (error) {
      services.log.log(
        LogLevel.warning,
        'A sign-in could not be retried (${error.runtimeType})',
      );
    } finally {
      _retrying.remove(instanceId);
    }
  }

  ServiceResult<void> remove(
    ActiveInstance instance,
    List<int> ids,
    RemoveOptions options, {
    required Set<int> affected,
  }) => _write(
    instance,
    affected,
    (provider) => switch (ids) {
      [final id] => provider.remove(id, options),
      _ => provider.removeMany(ids, options),
    },
  );

  ServiceResult<void> grabNow(
    ActiveInstance instance,
    int id, {
    required Set<int> affected,
  }) => _write(instance, affected, (provider) => provider.grabNow(id));

  ServiceResult<void> _write(
    ActiveInstance instance,
    Set<int> ids,
    ServiceResult<void> Function(QueueProvider provider) send,
  ) async {
    final provider = instance.capability(CapabilityKind.queue);
    if (!instance.isCurrent || provider == null) {
      return const Err(Unreachable());
    }
    final log = ref.read(appServicesProvider).log;
    final feed = _feeds[instance.instance.id];
    feed?.writing.addAll(ids);
    _publish();
    try {
      return await send(provider);
    } catch (error) {
      log.log(LogLevel.error, 'A queue change failed (${error.runtimeType})');
      return const Err(OutcomeUnknown());
    } finally {
      if (feed != null && !_disposed) {
        feed
          ..writing.removeAll(ids)
          ..settling.addAll(ids)
          ..generation += 1
          ..failures = 0;
        _publish();
        if (feed.polled) unawaited(_read(feed));
      }
    }
  }

  static bool _isForeground(AppLifecycleState? state) => switch (state) {
    null || AppLifecycleState.resumed || AppLifecycleState.inactive => true,
    AppLifecycleState.hidden ||
    AppLifecycleState.paused ||
    AppLifecycleState.detached => false,
  };

  bool _wanted(String instanceId) =>
      _foreground && (_watchers > 0 || (_watchersOf[instanceId] ?? 0) > 0);

  void _apply() {
    if (_disposed) return;
    final changed = [
      for (final feed in _feeds.values)
        if (_wanted(feed.id) != feed.polled) feed,
    ];
    if (changed.isEmpty) return;
    for (final feed in changed) {
      feed.polled = !feed.polled;
      if (!feed.polled) {
        feed.timer?.cancel();
        if (feed.items != null) feed.outdated = true;
      }
    }
    final started = changed.where((feed) => feed.polled).toList();
    if (started.isNotEmpty) {
      _reconcile(ref.read(appServicesProvider).registry.scope);
      for (final feed in started) {
        if (identical(_feeds[feed.id], feed)) {
          unawaited(_read(feed..failures = 0));
        }
      }
    }
    _publish();
  }

  void _reconcile(ProfileScope? scope) {
    final providers = scope?.providers(CapabilityKind.queue) ?? const [];
    _order = [for (final (active, _) in providers) active.instance.id];
    _feeds.removeWhere((id, feed) {
      final gone = !_order.contains(id);
      if (gone) feed.timer?.cancel();
      return gone;
    });
    for (final (active, _) in providers) {
      final id = active.instance.id;
      var feed = _feeds[id];
      if (feed != null &&
          !identical(feed.instance.context.http, active.context.http)) {
        feed.timer?.cancel();
        feed = null;
      }
      if (feed == null) {
        feed = _feeds[id] = _Feed(active)..polled = _wanted(id);
        if (feed.polled) unawaited(_read(feed));
        continue;
      }
      final wasLatched = feed.instance.instance.authFailed;
      feed.instance = active;
      if (wasLatched && !active.instance.authFailed) {
        feed
          ..failure = null
          ..failures = 0;
        if (feed.polled) unawaited(_read(feed));
      }
    }
  }

  Future<void> _read(_Feed feed) =>
      feed.reading ??= _readNow(feed).whenComplete(() => feed.reading = null);

  Future<void> _readNow(_Feed feed) async {
    await null;
    while (!_disposed && identical(_feeds[feed.id], feed)) {
      feed.timer?.cancel();
      if (feed.instance.instance.authFailed) {
        feed.failure = feed.instance.instance.authFailure;
        _publish();
        return;
      }
      final scope = ref.read(appServicesProvider).registry.scope;
      if (scope == null) return;
      final generation = feed.generation;
      feed.reads += 1;
      Result<List<QueueItem>, ServiceFailure>? result;
      await for (final answer in scope.aggregate(
        CapabilityKind.queue,
        (provider) => provider.queue(withEpisodes: true),
        where: (instance, _) => instance.instance.id == feed.id,
      )) {
        result = answer.parts.firstOrNull?.result;
      }
      if (_disposed || !identical(_feeds[feed.id], feed)) return;
      if (result == null) return;
      if (generation != feed.generation) continue;
      switch (result) {
        case Ok(:final value):
          feed
            ..items = List.unmodifiable(value)
            ..fetchedAt = DateTime.now()
            ..failure = null
            ..failures = 0
            ..outdated = !feed.polled && feed.outdated;
        case Err(:final error):
          feed
            ..failure = error
            ..failures += 1;
      }
      feed.settling.clear();
      _publish();
      if (feed.polled) {
        final pause = queuePollInterval * pow(2, min(feed.failures, 3)).toInt();
        feed.timer = Timer(
          pause > queueMaxPollInterval ? queueMaxPollInterval : pause,
          () => unawaited(_read(feed)),
        );
      }
      return;
    }
  }

  void _publish() {
    if (!_disposed) state = _snapshot();
  }

  QueueState _snapshot() => QueueState([
    for (final id in _order)
      if (_feeds[id] case final feed?) feed.snapshot(),
  ]);
}

final class _Feed {
  _Feed(this.instance);

  ActiveInstance instance;
  List<QueueItem>? items;
  DateTime? fetchedAt;
  ServiceFailure? failure;
  var outdated = false;

  var polled = false;

  var failures = 0;

  var reads = 0;

  var generation = 0;

  final writing = <int>{};
  final settling = <int>{};
  Timer? timer;
  Future<void>? reading;

  String get id => instance.instance.id;

  InstanceQueue snapshot() => InstanceQueue(
    instance: instance,
    items: items,
    fetchedAt: fetchedAt,
    failure: failure,
    outdated: outdated,
    busy: {...writing, ...settling},
  );
}
