import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import 'calendar_data.dart';
import 'service_answer.dart';
import 'today.dart';

abstract class ServiceReadNotifier<P extends Capability, T>
    extends Notifier<ServiceAnswers<T>?> {
  CapabilityKind<P> get kind;

  bool offers(P provider) => true;

  bool asks(ActiveInstance active) => true;

  ServiceResult<List<T>> read(P provider);

  var _answers = <ServiceAnswer<T>>[];

  final _underWay = <StreamSubscription<void>, Completer<void>>{};

  final _latest = <String, int>{};
  var _reads = 0;

  @override
  ServiceAnswers<T>? build() {
    ref.watch(scopeProvider.select(_servicesKey));
    final lifecycle = AppLifecycleListener(onResume: () => unawaited(reload()));
    ref.listen(calendarRefreshProvider, (_, _) => unawaited(reload()));
    ref.onDispose(() {
      lifecycle.dispose();
      for (final MapEntry(key: subscription, value: done)
          in _underWay.entries) {
        unawaited(subscription.cancel());
        done.complete();
      }
      _underWay.clear();
      _latest.clear();
    });

    final scope = ref.read(scopeProvider);
    if (scope == null) return null;
    _answers = [
      for (final (active, provider) in scope.providers(kind))
        if (asks(active) && offers(provider))
          ServiceAnswer(
            instanceId: active.instance.id,
            name: active.instance.name,
            loading: true,
          ),
    ];
    unawaited(_load(scope));
    return List.unmodifiable(_answers);
  }

  Future<bool>? _polling;

  Future<bool> poll() =>
      _polling ??= _poll().whenComplete(() => _polling = null);

  Future<bool> _poll() async {
    final scope = ref.read(scopeProvider);
    if (scope == null) return false;
    if (_underWay.isEmpty) await _load(scope);
    return _answers.isNotEmpty &&
        _answers.every((answer) => answer.failure == null);
  }

  Future<void> reload({String? instanceId}) async {
    final scope = ref.read(scopeProvider);
    if (scope == null) return;
    if (instanceId == null) {
      final reading = _polling;
      if (reading != null) {
        await reading;
        return;
      }
    }
    _answers = [
      for (final answer in _answers)
        instanceId == null || answer.instanceId == instanceId
            ? answer.reading()
            : answer,
    ];
    state = List.unmodifiable(_answers);
    await _load(scope, instanceId: instanceId);
  }

  Future<void> _load(ProfileScope scope, {String? instanceId}) {
    final number = ++_reads;
    for (final answer in _answers) {
      if (instanceId == null || answer.instanceId == instanceId) {
        _latest[answer.instanceId] = number;
      }
    }
    final done = Completer<void>();
    late final StreamSubscription<void> subscription;
    subscription = scope
        .aggregate<P, List<T>>(
          kind,
          read,
          where: (active, provider) =>
              (instanceId == null || active.instance.id == instanceId) &&
              asks(active) &&
              offers(provider),
        )
        .listen(
          (aggregate) => _take(aggregate, number),
          onDone: () {
            _underWay.remove(subscription);
            done.complete();
          },
        );
    _underWay[subscription] = done;
    return done.future;
  }

  void _take(Aggregate<List<T>> aggregate, int number) {
    var changed = false;
    for (final part in aggregate.parts) {
      final id = part.instance.instance.id;
      final result = part.result;
      if (result == null || _latest[id] != number) continue;
      _latest.remove(id);
      final index = _answers.indexWhere((answer) => answer.instanceId == id);
      if (index < 0) continue;
      _answers[index] = switch (result) {
        Ok(:final value) => _answers[index].answered(
          value,
          ref.read(clockProvider)(),
        ),
        Err(:final error) => _answers[index].failed(error),
      };
      changed = true;
    }
    if (changed) state = List.unmodifiable(_answers);
  }

  String? _servicesKey(ProfileScope? scope) => scope == null
      ? null
      : jsonEncode([
          scope.profileId,
          for (final active in scope.instances)
            if (active.capabilities.contains(kind) && asks(active))
              [
                active.instance.id,
                active.instance.name,
                identityHashCode(active.context.http),
              ],
        ]);
}
