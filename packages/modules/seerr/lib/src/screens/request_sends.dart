library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../adapters/destinations.dart';
import 'manage/manage_changes.dart';
import 'quota_controller.dart';
import 'seasons_controller.dart';
import 'seerr_source.dart';
import 'title_news.dart';

typedef SendKey = ({String instanceId, DiscoveryRef title, bool is4k});

enum SendMark { sending, unknown }

final requestSendsProvider =
    NotifierProvider<RequestSends, Map<SendKey, SendMark>>(RequestSends.new);

final class RequestSends extends Notifier<Map<SendKey, SendMark>> {
  @override
  Map<SendKey, SendMark> build() => const {};

  final _seen = <SendKey, Set<int>>{};

  Set<int>? seenBefore(SendKey key) => _seen[key];

  Future<Result<MediaRequest, ServiceFailure>>? send(
    SeerrSource source,
    DiscoveryTitle title, {
    required bool is4k,
    List<int> seasons = const [],
    Destination? destination,
    Set<int> seen = const {},
  }) {
    final wanted = DiscoveryRef(
      mediaType: title.mediaType,
      tmdbId: title.tmdbId,
    );
    final key = (instanceId: source.instanceId, title: wanted, is4k: is4k);
    final before = state[key];
    if (before == SendMark.sending) return null;
    if (before != SendMark.unknown || !_seen.containsKey(key)) {
      _seen[key] = seen;
    }
    _mark(key, SendMark.sending);
    return _send(source, title, key, seasons, destination, before);
  }

  Future<Result<MediaRequest, ServiceFailure>> _send(
    SeerrSource source,
    DiscoveryTitle title,
    SendKey key,
    List<int> seasons,
    Destination? destination,
    SendMark? before,
  ) async {
    final result = await source.guard(
      () => source.requests.request(
        title,
        is4k: key.is4k,
        seasons: seasons,
        destination: destination,
      ),
      otherwise: const OutcomeUnknown(),
    );
    if (!ref.mounted) return result;
    ref.read(titleChangesProvider((source, key.title)).notifier).changed();
    ref
        .read(listChangesProvider((source, SeerrList.requests)).notifier)
        .changed();
    ref
      ..invalidate(seasonsProvider)
      ..invalidate(quotaProvider(source));
    _mark(key, switch (result) {
      Ok() => null,
      Err(error: OutcomeUnknown()) => SendMark.unknown,
      Err() => before,
    });
    return result;
  }

  void _mark(SendKey key, SendMark? mark) {
    final marks = {...state};
    if (mark == null) {
      marks.remove(key);
      _seen.remove(key);
    } else {
      marks[key] = mark;
    }
    state = marks;
  }
}
