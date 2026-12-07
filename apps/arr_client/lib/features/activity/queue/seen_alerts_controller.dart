library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import 'queue_controller.dart';

final seenAlertsProvider =
    NotifierProvider<SeenAlertsController, Set<AlertMark>>(
      SeenAlertsController.new,
    );

class SeenAlertsController extends Notifier<Set<AlertMark>> {
  String? _profile;
  var _loaded = false;
  Future<void> _ready = Future<void>.value();

  @override
  Set<AlertMark> build() {
    final profile = ref.watch(
      scopeProvider.select((scope) => scope?.profileId),
    );
    _profile = profile;
    _loaded = false;
    ref.listen(queueProvider, (_, _) => _prune());
    _ready = profile == null ? Future<void>.value() : _load(profile);
    return const {};
  }

  Map<String, List<QueueItem>> _fresh() => {
    for (final queue in ref.read(queueProvider).queues)
      if (!queue.isStale && queue.items != null)
        queue.instance.instance.id: queue.items!,
  };

  Future<void> _load(String profile) async {
    final services = ref.read(appServicesProvider);
    try {
      final saved = await services.preferences.seenAlerts(profile);
      if (!ref.mounted || _profile != profile) return;
      state = {...saved, ...state};
      _loaded = true;
      _prune();
    } catch (error) {
      services.log.log(
        LogLevel.warning,
        'The alerts marked as seen were not read (${error.runtimeType})',
      );
    }
  }

  Set<AlertMark> current() => QueueAlerts.marksOf(_fresh());

  Future<void> markAll(Set<AlertMark> marks) async {
    await _ready;
    if (!ref.mounted) return;
    final fresh = _fresh();
    _set({
      for (final mark in state)
        if (!fresh.containsKey(mark.instanceId)) mark,
      ...marks,
    });
  }

  Future<void> showAgain() async {
    await _ready;
    if (ref.mounted) _set(const {});
  }

  void _prune() {
    if (!_loaded) return;
    final fresh = _fresh();
    final current = QueueAlerts.marksOf(fresh);
    final kept = {
      for (final mark in state)
        if (!fresh.containsKey(mark.instanceId) || current.contains(mark)) mark,
    };
    if (kept.length != state.length) _set(kept);
  }

  void _set(Set<AlertMark> marks) {
    state = marks;
    final profile = _profile;
    if (profile == null) return;
    final services = ref.read(appServicesProvider);
    unawaited(
      services.preferences.saveSeenAlerts(profile, marks).catchError((
        Object error,
      ) {
        services.log.log(
          LogLevel.warning,
          'The alerts marked as seen were not saved (${error.runtimeType})',
        );
      }),
    );
  }
}
