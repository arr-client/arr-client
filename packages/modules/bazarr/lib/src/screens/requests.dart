library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'bazarr_source.dart';

typedef RequestKey = ({String instanceId, SubtitleMedia media});

enum RequestState { sending, sent, unknown }

final requestsProvider =
    NotifierProvider<RequestsController, Map<RequestKey, RequestState>>(
      RequestsController.new,
    );

final class RequestsController extends Notifier<Map<RequestKey, RequestState>> {
  @override
  Map<RequestKey, RequestState> build() => const {};

  Future<Result<void, ServiceFailure>>? send(
    BazarrSource source,
    SubtitleMedia media,
    ServiceResult<void> Function() write, {
    required bool queued,
  }) {
    final key = (instanceId: source.instanceId, media: media);
    if (state[key] == RequestState.sending) return null;
    _mark(key, RequestState.sending);
    return _send(source, key, write, queued);
  }

  Future<Result<void, ServiceFailure>> _send(
    BazarrSource source,
    RequestKey key,
    ServiceResult<void> Function() write,
    bool queued,
  ) async {
    final result = await source.guard(write, otherwise: const OutcomeUnknown());
    if (ref.mounted) {
      _mark(key, switch (result) {
        Ok() when queued => RequestState.sent,
        Err(error: OutcomeUnknown()) => RequestState.unknown,
        Ok() || Err() => null,
      });
    }
    return result;
  }

  void forget(BazarrSource source, SubtitleMedia media) {
    final key = (instanceId: source.instanceId, media: media);
    if (state[key] case RequestState.sent || RequestState.unknown) {
      _mark(key, null);
    }
  }

  void _mark(RequestKey key, RequestState? mark) {
    final marks = {...state};
    if (mark == null) {
      marks.remove(key);
    } else {
      marks[key] = mark;
    }
    state = marks;
  }
}
