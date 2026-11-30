/// The changes asked of a server about its requests and issues. They outlive
/// the screens, so that one under way is not sent again by leaving a screen and
/// coming back.
library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../quota_controller.dart';
import '../request_sends.dart';
import '../seasons_controller.dart';
import '../seerr_source.dart';
import '../title_news.dart';

/// What a server lists that a change can make out of date.
enum SeerrList {
  /// Its requests.
  requests,

  /// Its issues, and each one's own page.
  issues,
}

/// Counts the changes sent that concern one list of one instance.
final listChangesProvider = NotifierProvider.autoDispose
    .family<ListChanges, int, (SeerrSource, SeerrList)>((_) => ListChanges());

/// Holds the count of [listChangesProvider].
final class ListChanges extends Notifier<int> {
  @override
  int build() => 0;

  /// Has whoever shows the list read it again.
  void changed() => state++;
}

/// What one change is about.
enum ChangeKind {
  /// Approving, declining, retrying or deleting a request.
  request,

  /// Resolving or reopening an issue.
  issueStatus,

  /// Commenting on an issue.
  comment,

  /// Reporting an issue with a title.
  report,
}

/// One thing of one instance that is changed, by the instance's id, so that it
/// is kept over a reconnection. [target] is the id of a request or issue, or the
/// title reported.
typedef ChangeKey = ({String instanceId, ChangeKind kind, Object target});

/// The marks of the changes that have one.
final manageSendsProvider =
    NotifierProvider<ManageSends, Map<ChangeKey, SendMark>>(ManageSends.new);

/// Sends changes, one at a time for each thing changed.
final class ManageSends extends Notifier<Map<ChangeKey, SendMark>> {
  @override
  Map<ChangeKey, SendMark> build() => const {};

  /// Sends [write], once. Null, with nothing sent, while a change with the same
  /// [kind] and [target] is on its way; found before anything is awaited, so
  /// that a second call cannot overtake the first.
  ///
  /// [title] is the one whose availability or requests the change may alter.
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
    // Whatever the answer, what the screens show may be out of date.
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
      // A refusal says nothing about an earlier change.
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
