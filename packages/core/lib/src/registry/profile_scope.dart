import 'dart:async';

import '../logging/log_level.dart';
import '../logging/logger.dart';
import '../module/capability.dart';
import '../module/capability_kind.dart';
import '../module/result.dart';
import '../module/service_failure.dart';
import '../module/service_result.dart';
import 'active_instance.dart';
import 'aggregate.dart';

final class ProfileScope {
  ProfileScope({
    required this.profileId,
    required this.instances,
    required this._isCurrent,
    required this._log,
  });

  final String profileId;

  final List<ActiveInstance> instances;

  final bool Function() _isCurrent;
  final Logger _log;

  bool get isCurrent => _isCurrent();

  ActiveInstance? instance(String id) =>
      instances.where((active) => active.instance.id == id).firstOrNull;

  Set<CapabilityKind> get capabilities => {
    for (final active in instances) ...active.capabilities,
  };

  List<(ActiveInstance, T)> providers<T extends Capability>(
    CapabilityKind<T> kind,
  ) {
    final found = <(ActiveInstance, T)>[];
    for (final active in instances) {
      try {
        if (active.capability(kind) case final provider?) {
          found.add((active, provider));
        }
      } catch (error, stackTrace) {
        _report(error, stackTrace);
      }
    }
    return found;
  }

  Stream<Aggregate<R>> aggregate<T extends Capability, R>(
    CapabilityKind<T> kind,
    ServiceResult<R> Function(T provider) read, {
    bool Function(ActiveInstance instance, T provider)? where,
  }) {
    final parts = <InstanceResult<R>>[];
    final asked = <(int, T)>[];
    for (final active in instances) {
      try {
        final provider = active.capability(kind);
        if (provider == null || !(where?.call(active, provider) ?? true)) {
          continue;
        }
        asked.add((parts.length, provider));
        parts.add(InstanceResult(active));
      } catch (error, stackTrace) {
        _report(error, stackTrace);
        parts.add(InstanceResult(active, const Err(MalformedResponse())));
      }
    }

    final controller = StreamController<Aggregate<R>>();
    var pending = asked.length;
    void emit() => controller.add(
      Aggregate([
        for (final part in parts)
          if (part.instance.isCurrent) part,
      ]),
    );

    Future<void> ask(int index, T provider) async {
      Result<R, ServiceFailure> result;
      try {
        result = await read(provider);
      } catch (error, stackTrace) {
        _report(error, stackTrace);
        result = const Err(MalformedResponse());
      }
      parts[index] = InstanceResult(parts[index].instance, result);
      emit();
      if (--pending == 0) unawaited(controller.close());
    }

    controller.onListen = () {
      emit();
      if (pending == 0) unawaited(controller.close());
      for (final (index, provider) in asked) {
        unawaited(ask(index, provider));
      }
    };
    return controller.stream.where((_) => isCurrent);
  }

  void _report(Object error, StackTrace stackTrace) => _log.log(
    LogLevel.error,
    'A module failed to read (${error.runtimeType})',
    stackTrace: stackTrace,
  );
}
