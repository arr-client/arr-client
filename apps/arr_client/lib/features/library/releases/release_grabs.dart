library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';

typedef GrabKey = ({String instanceId, int indexerId, String guid});

GrabKey grabKey(String instanceId, Release release) =>
    (instanceId: instanceId, indexerId: release.indexerId, guid: release.guid);

final releaseGrabsProvider =
    NotifierProvider<ReleaseGrabsController, Map<GrabKey, GrabMark>>(
      ReleaseGrabsController.new,
    );

final class ReleaseGrabsController extends Notifier<Map<GrabKey, GrabMark>> {
  @override
  Map<GrabKey, GrabMark> build() => const {};

  Future<Result<void, ServiceFailure>>? grab(
    ActiveInstance instance,
    Release release, {
    ReleaseMatch? match,
  }) {
    final key = grabKey(instance.instance.id, release);
    final before = state[key];
    if (before == GrabMark.sending || before == GrabMark.accepted) return null;
    final provider = instance.capability(CapabilityKind.release);
    if (!instance.isCurrent || provider == null) {
      return Future.value(const Err(Unreachable()));
    }
    if (instance.instance.authFailed) {
      return Future.value(Err(instance.instance.authFailure));
    }
    _mark(key, GrabMark.sending);
    return _send(provider, release, key, before, match);
  }

  Future<Result<void, ServiceFailure>> _send(
    ReleaseProvider provider,
    Release release,
    GrabKey key,
    GrabMark? before,
    ReleaseMatch? match,
  ) async {
    final log = ref.read(appServicesProvider).log;
    Result<void, ServiceFailure> result;
    try {
      result = match != null && provider is ReleaseControls
          ? await provider.grabAs(release, match)
          : await provider.grab(release);
    } catch (error) {
      log.log(LogLevel.error, 'A grab failed (${error.runtimeType})');
      result = const Err(OutcomeUnknown());
    }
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
