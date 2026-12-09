library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import 'prowlarr_source.dart';

typedef GrabKey = ({String instanceId, int indexerId, String guid});

GrabKey grabKey(String instanceId, Release release) =>
    (instanceId: instanceId, indexerId: release.indexerId, guid: release.guid);

enum BatchStatus { sent, notReported, unknown, notSent, skipped }

typedef BatchItem = ({
  Release release,
  BatchStatus status,
  ServiceFailure? failure,
});

const batchLimit = 10;

bool nothingSent(ServiceFailure failure) => switch (failure) {
  Validation() ||
  AuthFailed() ||
  Forbidden() ||
  DnsFailure() ||
  CertificateUntrusted() ||
  CertificateChanged() ||
  WrongService() ||
  HostRejected() ||
  UnsupportedVersion() ||
  WritesRefused() ||
  PermissionDenied() ||
  NotReady() => true,
  Unreachable(:final connectionFailed) => connectionFailed,
  ProxyInterception() ||
  Redirected() ||
  RenamingRefused() ||
  PartlyDeleted() ||
  NotFound() ||
  Conflict() ||
  ServerError() ||
  MalformedResponse() ||
  OutcomeUnknown() => false,
};

final grabsProvider = NotifierProvider<GrabsController, Map<GrabKey, GrabMark>>(
  GrabsController.new,
);

final class GrabsController extends Notifier<Map<GrabKey, GrabMark>> {
  @override
  Map<GrabKey, GrabMark> build() => const {};

  Future<Result<void, ServiceFailure>>? grab(
    ProwlarrSource source,
    Release release, {
    int? downloadClientId,
  }) {
    final key = grabKey(source.instanceId, release);
    final before = state[key];
    if (before == GrabMark.sending || before == GrabMark.accepted) return null;
    _mark(key, GrabMark.sending);
    return _send(source, release, key, before, downloadClientId);
  }

  Future<Result<void, ServiceFailure>> _send(
    ProwlarrSource source,
    Release release,
    GrabKey key,
    GrabMark? before,
    int? downloadClientId,
  ) async {
    final result = await source.guard(
      () => source.provider.grab(release, downloadClientId: downloadClientId),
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

  final _confirming = <Object>{};

  bool beginConfirm(Object what) => _confirming.add(what);

  void endConfirm(Object what) => _confirming.remove(what);

  Future<List<BatchItem>>? grabMany(
    ProwlarrSource source,
    List<Release> releases,
  ) {
    final seen = <ReleaseKey>{};
    final sendable = <Release>[];
    final skipped = <ReleaseKey>{};
    final ordered = <Release>[];
    for (final release in releases) {
      if (!seen.add(release.key)) continue;
      ordered.add(release);
      if (state[grabKey(source.instanceId, release)] == null) {
        sendable.add(release);
      } else {
        skipped.add(release.key);
      }
    }
    if (sendable.isEmpty || sendable.length > batchLimit) return null;
    final marks = {...state};
    for (final release in sendable) {
      marks[grabKey(source.instanceId, release)] = GrabMark.sending;
    }
    state = marks;
    return _sendMany(source, ordered, sendable, skipped);
  }

  Future<List<BatchItem>> _sendMany(
    ProwlarrSource source,
    List<Release> ordered,
    List<Release> sendable,
    Set<ReleaseKey> skipped,
  ) async {
    final result = await source.guard(
      () => source.provider.grabMany(sendable),
      otherwise: const OutcomeUnknown(),
    );
    final items = <BatchItem>[
      for (final release in ordered)
        if (skipped.contains(release.key))
          (release: release, status: BatchStatus.skipped, failure: null)
        else
          switch (result) {
            Ok(:final value) when value.contains(release.key) => (
              release: release,
              status: BatchStatus.sent,
              failure: null,
            ),
            Ok() => (
              release: release,
              status: BatchStatus.notReported,
              failure: null,
            ),
            Err(:final error) when nothingSent(error) => (
              release: release,
              status: BatchStatus.notSent,
              failure: error,
            ),
            Err(:final error) => (
              release: release,
              status: BatchStatus.unknown,
              failure: error,
            ),
          },
    ];
    if (ref.mounted) {
      final marks = {...state};
      for (final item in items) {
        final key = grabKey(source.instanceId, item.release);
        switch (item.status) {
          case BatchStatus.sent:
            marks[key] = GrabMark.accepted;
          case BatchStatus.notReported || BatchStatus.unknown:
            marks[key] = GrabMark.unknown;
          case BatchStatus.notSent:
            marks.remove(key);
          case BatchStatus.skipped:
            break;
        }
      }
      state = marks;
    }
    return items;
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
