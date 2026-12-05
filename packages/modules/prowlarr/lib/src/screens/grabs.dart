library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import 'prowlarr_source.dart';

typedef GrabKey = ({String instanceId, int indexerId, String guid});

GrabKey grabKey(String instanceId, Release release) =>
    (instanceId: instanceId, indexerId: release.indexerId, guid: release.guid);

final grabsProvider = NotifierProvider<GrabsController, Map<GrabKey, GrabMark>>(
  GrabsController.new,
);

final class GrabsController extends Notifier<Map<GrabKey, GrabMark>> {
  @override
  Map<GrabKey, GrabMark> build() => const {};

  Future<Result<void, ServiceFailure>>? grab(
    ProwlarrSource source,
    Release release,
  ) {
    final key = grabKey(source.instanceId, release);
    final before = state[key];
    if (before == GrabMark.sending || before == GrabMark.accepted) return null;
    _mark(key, GrabMark.sending);
    return _send(source, release, key, before);
  }

  Future<Result<void, ServiceFailure>> _send(
    ProwlarrSource source,
    Release release,
    GrabKey key,
    GrabMark? before,
  ) async {
    final result = await source.guard(
      () => source.provider.grab(release),
      otherwise: const OutcomeUnknown(),
    );
    if (ref.mounted) {
      _mark(key, switch (result) {
        Ok() => GrabMark.accepted,
        Err(error: OutcomeUnknown()) => GrabMark.unknown,
        Err() => before,
      });
    }
    return result;
  }

  void forgetAccepted(String instanceId) {
    bool forgotten(GrabKey key, GrabMark mark) =>
        key.instanceId == instanceId && mark == GrabMark.accepted;
    if (state.entries.any((entry) => forgotten(entry.key, entry.value))) {
      state = {...state}..removeWhere(forgotten);
    }
  }

  void _mark(GrabKey key, GrabMark? mark) {
    final marks = {...state};
    if (mark == null) {
      marks.remove(key);
    } else {
      marks[key] = mark;
    }
    state = marks;
  }
}
