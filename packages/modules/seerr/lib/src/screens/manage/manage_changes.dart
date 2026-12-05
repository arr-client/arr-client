library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../quota_controller.dart';
import '../request_sends.dart';
import '../seasons_controller.dart';
import '../seerr_source.dart';
import '../title_news.dart';

enum SeerrList { requests, issues }

final listChangesProvider = NotifierProvider.autoDispose
    .family<ListChanges, int, (SeerrSource, SeerrList)>((_) => ListChanges());

final class ListChanges extends Notifier<int> {
  @override
  int build() => 0;

  void changed() => state++;
}

enum ChangeKind { request, issueStatus, comment, report }

typedef ChangeKey = ({String instanceId, ChangeKind kind, Object target});

final manageSendsProvider =
    NotifierProvider<ManageSends, Map<ChangeKey, SendMark>>(ManageSends.new);

final class ManageSends extends Notifier<Map<ChangeKey, SendMark>> {
  @override
  Map<ChangeKey, SendMark> build() => const {};

  Future<Result<T, ServiceFailure>>? send<T>(
    SeerrSource source,
    ChangeKind kind,
    Object target,
    ServiceResult<T> Function() write, {
    DiscoveryRef? title,
  }) {
    final key = (instanceId: source.instanceId, kind: kind, target: target);
    final before = state[key];
    if (before == SendMark.sending) return null;
    _mark(key, SendMark.sending);
    return _send(source, key, write, title, before);
  }

  Future<Result<T, ServiceFailure>> _send<T>(
    SeerrSource source,
    ChangeKey key,
    ServiceResult<T> Function() write,
    DiscoveryRef? title,
    SendMark? before,
  ) async {
    final result = await source.guard(write, otherwise: const OutcomeUnknown());
    if (!ref.mounted) return result;
    final list = key.kind == ChangeKind.request
        ? SeerrList.requests
        : SeerrList.issues;
    ref.read(listChangesProvider((source, list)).notifier).changed();
    if (title != null) {
      ref.read(titleChangesProvider((source, title)).notifier).changed();
      ref
        ..invalidate(seasonsProvider)
        ..invalidate(quotaProvider(source));
    }
    _mark(key, switch (result) {
      Ok() => null,
      Err(error: OutcomeUnknown()) => SendMark.unknown,
      Err() => before,
    });
    return result;
  }

  void _mark(ChangeKey key, SendMark? mark) {
    final marks = {...state};
    if (mark == null) {
      marks.remove(key);
    } else {
      marks[key] = mark;
    }
    state = marks;
  }
}
