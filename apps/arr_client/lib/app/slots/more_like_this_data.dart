library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/calendar/today.dart';
import '../../features/discover/discover_data.dart';
import '../../features/discover/discover_rails_data.dart';
import '../providers.dart';

const moreLikeThisLimit = 20;

typedef MoreLikeThisKey = ({ItemRef item, DiscoveryRef title});

final class MoreLikeThis {
  const MoreLikeThis({
    this.discoveryId,
    this.titles,
    this.held = const {},
    this.readAt,
    this.reading = false,
    this.failure,
  });

  final String? discoveryId;

  final List<DiscoveryTitle>? titles;

  final Map<int, LibraryItem> held;

  final DateTime? readAt;

  final bool reading;

  final ServiceFailure? failure;

  MoreLikeThis loading() => MoreLikeThis(
    discoveryId: discoveryId,
    titles: titles,
    held: held,
    readAt: readAt,
    reading: true,
  );

  MoreLikeThis failed(ServiceFailure failure) => MoreLikeThis(
    discoveryId: discoveryId,
    titles: titles,
    held: held,
    readAt: readAt,
    failure: failure,
  );

  DateTime? staleSince(DateTime now) {
    final at = readAt;
    if (titles == null || at == null) return null;
    if (failure != null || now.difference(at) > discoverRailStale) return at;
    return null;
  }
}

final moreLikeThisProvider = NotifierProvider.autoDispose
    .family<MoreLikeThisNotifier, MoreLikeThis, MoreLikeThisKey>(
      MoreLikeThisNotifier.new,
    );

class MoreLikeThisNotifier extends Notifier<MoreLikeThis> {
  MoreLikeThisNotifier(this.key);

  final MoreLikeThisKey key;

  var _round = 0;

  @override
  MoreLikeThis build() {
    final link = ref.keepAlive();
    final timer = Timer(ref.read(discoverCacheTtlProvider), link.close);
    ref
      ..onDispose(timer.cancel)
      ..listen(scopeProvider, (_, _) => unawaited(reload()));
    Future.microtask(reload);
    return const MoreLikeThis(reading: true);
  }

  Future<void> reload() async {
    if (!ref.mounted) return;
    final round = ++_round;
    state = state.loading();
    final scope = ref.read(scopeProvider);
    final source = scope?.providers(CapabilityKind.discovery).firstOrNull;
    if (scope == null || source == null) {
      state = state.failed(const NotFound());
      return;
    }
    final (active, provider) = source;
    Result<ResultPage<DiscoveryTitle>, ServiceFailure> answer;
    try {
      answer = await provider.similar(key.title);
    } on Object {
      answer = const Err(MalformedResponse());
    }
    if (!ref.mounted || round != _round) return;
    switch (answer) {
      case Err(:final error):
        state = state.failed(error);
      case Ok(:final value):
        final titles = [
          for (final entry in value.items)
            if (entry.tmdbId != key.title.tmdbId ||
                entry.mediaType != key.title.mediaType)
              entry,
        ].take(moreLikeThisLimit).toList();
        final held = await _held(scope);
        if (!ref.mounted || round != _round) return;
        state = MoreLikeThis(
          discoveryId: active.instance.id,
          titles: titles,
          held: held,
          readAt: ref.read(clockProvider)(),
        );
    }
  }

  Future<Map<int, LibraryItem>> _held(ProfileScope scope) async {
    final library = scope
        .instance(key.item.instanceId)
        ?.capability(CapabilityKind.library);
    if (library == null) return const {};
    final movies = key.title.mediaType == DiscoveryMediaType.movie;
    try {
      return switch (await library.list()) {
        Ok(:final value) => {
          for (final item in value)
            if (movies && item is Movie)
              ?item.ids.tmdb: item
            else if (!movies && item is Series)
              ?item.ids.tmdb: item,
        },
        Err() => const {},
      };
    } on Object {
      return const {};
    }
  }
}
