import 'dart:async';

import 'package:flutter/foundation.dart' show setEquals;

import '../instances/probe_snapshot.dart';
import '../instances/profile_repository.dart';
import '../logging/diagnostic_log.dart';
import '../logging/log_level.dart';
import '../module/result.dart';
import '../module/service_failure.dart';
import '../network/service_http_client.dart';
import '../platform/network_connectivity.dart';
import '../platform/network_status.dart';
import '../platform/network_transport.dart';
import 'active_instance.dart';
import 'instance_connection.dart';
import 'instance_registry.dart';
import 'module_registry.dart';
import 'profile_scope.dart';

final class InstanceProber {
  InstanceProber({
    required this._registry,
    required this._modules,
    required this._profiles,
    required this._connectivity,
    required this._log,
  });

  final InstanceRegistry _registry;
  final ModuleRegistry _modules;
  final ProfileRepository _profiles;
  final NetworkConnectivity _connectivity;
  final DiagnosticLog _log;

  StreamSubscription<ProfileScope?>? _scopes;
  StreamSubscription<NetworkStatus>? _network;

  final _underWay = <ServiceHttpClient>{};

  final _latched = <String>{};

  Set<NetworkTransport>? _transports;
  var _closed = false;

  void start() {
    if (_scopes != null) throw StateError('Already started');
    _scopes = _registry.changes.listen((_) => _probeUnknown());
    _network = _connectivity.changes.listen(
      _onNetwork,
      onError: (Object error) => _warn('The network could not be read', error),
    );
    unawaited(_readNetwork());
    _probeUnknown();
  }

  void probe(String instanceId) {
    final active = _registry.scope?.instance(instanceId);
    if (active == null || active.instance.authFailed) return;
    unawaited(_probe(active));
  }

  Future<void> close() async {
    _closed = true;
    await _scopes?.cancel();
    await _network?.cancel();
  }

  void _probeUnknown() {
    if (_closed) return;
    for (final active in _registry.scope?.instances ?? <ActiveInstance>[]) {
      final id = active.instance.id;
      if (active.instance.authFailed) {
        _latched.add(id);
        continue;
      }
      var unknown = active.connection is ConnectionUnknown;
      if (_latched.remove(id) && !unknown) {
        _registry.setConnection(active, const ConnectionUnknown());
        unknown = true;
      }
      if (unknown) unawaited(_probe(active));
    }
  }

  Future<void> _probe(ActiveInstance active) async {
    final client = active.context.http;
    if (_closed || !_underWay.add(client)) return;
    var reset = false;
    try {
      reset = await _check(active);
    } catch (error) {
      _warn('An instance could not be checked', error);
      _registry.setConnection(active, const ConnectionOffline(Unreachable()));
    } finally {
      _underWay.remove(client);
    }
    if (reset) _probeUnknown();
  }

  Future<bool> _check(ActiveInstance active) async {
    final id = active.instance.id;
    final used = await _profiles.instanceWithCredential(id);
    if (used == null || _closed || !active.isCurrent) return false;
    final saved = used.instance;
    if (saved.authFailed ||
        !saved.enabled ||
        saved.updatedAt != active.instance.updatedAt) {
      return false;
    }

    _registry.setConnection(active, const ConnectionProbing());
    final answer = await _ask(active);
    if (_closed || !active.isCurrent) return false;
    try {
      final recorded = switch (answer) {
        Ok(:final value) => await _profiles.recordProbe(used, value),
        Err(error: UnsupportedVersion(:final version)) =>
          await _profiles.recordUnsupportedVersion(used, version),
        Err() => true,
      };
      if (!recorded) return false;
    } catch (error) {
      _warn('A probe could not be recorded', error);
    }
    if (!active.isCurrent) return false;
    if (_registry.scope?.instance(id)?.connection is! ConnectionProbing) {
      return true;
    }
    _registry.setConnection(active, switch (answer) {
      Ok() => const ConnectionOnline(),
      Err(:final error) => ConnectionOffline(error),
    });
    return false;
  }

  Future<Result<ProbeSnapshot, ServiceFailure>> _ask(
    ActiveInstance active,
  ) async {
    try {
      return switch (await active.module.probe(active.context)) {
        Ok(:final value) => Ok(
          _modules.snapshotOf(active.instance.serviceType, value),
        ),
        Err(:final error) => Err(error),
      };
    } catch (error, stackTrace) {
      _log.log(
        LogLevel.error,
        'A module failed to probe (${error.runtimeType})',
        stackTrace: stackTrace,
      );
      return const Err(MalformedResponse());
    }
  }

  Future<void> _readNetwork() async {
    try {
      final status = await _connectivity.current();
      _transports ??= status.transports;
    } catch (error) {
      _warn('The network could not be read', error);
    }
  }

  void _onNetwork(NetworkStatus status) {
    final before = _transports;
    _transports = status.transports;
    if (before == null || setEquals(before, status.transports)) return;
    _registry.resetConnections();
  }

  void _warn(String message, Object error) =>
      _log.log(LogLevel.warning, '$message (${error.runtimeType})');
}
