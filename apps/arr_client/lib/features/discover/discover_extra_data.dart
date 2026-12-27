library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../calendar/today.dart';
import 'discover_because_data.dart';
import 'discover_data.dart';
import 'discover_rails_data.dart';

const discoverGenreShelfLimit = 3;

typedef DiscoverExtraKey = ({
  String instanceId,
  DiscoveryMediaType mediaType,
  DiscoveryOrder? order,
  DiscoveryFacet? facet,
  DateTime day,
});

RankedDiscovery? rankedOf(Object provider) =>
    provider is RankedDiscovery && provider.ranksTitles ? provider : null;

bool discoverRanks(DiscoveryProvider provider) => rankedOf(provider) != null;

final discoverExtraProvider =
    NotifierProvider.family<
      DiscoverExtraNotifier,
      DiscoverRail,
      DiscoverExtraKey
    >(DiscoverExtraNotifier.new);

class DiscoverExtraNotifier extends Notifier<DiscoverRail> {
  DiscoverExtraNotifier(this.key);

  final DiscoverExtraKey key;

  var _round = 0;

  @override
  DiscoverRail build() {
    ref.listen(discoverReloadProvider, (_, _) => unawaited(reload()));
    Future.microtask(reload);
    return const DiscoverRail(reading: true);
  }

  Future<void> reload() async {
    if (!ref.mounted) return;
    final round = ++_round;
    state = state.loading();
    final provider = ref
        .read(scopeProvider)
        ?.instance(key.instanceId)
        ?.capability(CapabilityKind.discovery);
    if (provider == null) {
      state = state.failed(const NotFound());
      return;
    }
    Result<ResultPage<DiscoveryTitle>, ServiceFailure> answer;
    try {
      final order = key.order;
      final facet = key.facet;
      final ranked = rankedOf(provider);
      if (order != null && ranked != null) {
        answer = await ranked.ranked(key.mediaType, order, today: key.day);
      } else if (facet != null) {
        answer = await provider.browse(key.mediaType, facet);
      } else {
        answer = const Err(NotFound());
      }
    } on Object {
      answer = const Err(MalformedResponse());
    }
    if (!ref.mounted || round != _round) return;
    state = switch (answer) {
      Ok(:final value) => DiscoverRail(
        titles: value.items,
        readAt: ref.read(clockProvider)(),
      ),
      Err(:final error) => state.failed(error),
    };
  }
}

typedef DiscoverHeldKey = ({String libraryId, DiscoveryMediaType mediaType});

typedef DiscoverHeld = ({DiscoveryHoldings holdings, Map<String, int> genres});

typedef DiscoverHeldAnswer = Result<DiscoverHeld, ServiceFailure>;

final discoverHeldProvider = FutureProvider.autoDispose
    .family<DiscoverHeldAnswer, DiscoverHeldKey>((ref, key) async {
      ref.watch(discoverReloadProvider);
      final link = ref.keepAlive();
      final timer = Timer(ref.read(discoverCacheTtlProvider), link.close);
      ref.onDispose(timer.cancel);
      final library = ref
          .read(scopeProvider)
          ?.instance(key.libraryId)
          ?.capability(CapabilityKind.library);
      if (library == null) {
        link.close();
        return const Err(NotFound());
      }
      final DiscoverHeldAnswer answer;
      try {
        answer = switch (await library.list()) {
          Ok(:final value) => Ok((
            holdings:
                (key.mediaType == DiscoveryMediaType.movie
                        ? libraryOfMovies(value)
                        : libraryOfSeries(value))
                    .holdings,
            genres: _genreCounts(value, key.mediaType),
          )),
          Err(:final error) => Err(error),
        };
      } on Object {
        link.close();
        return const Err(MalformedResponse());
      }
      if (answer is Err) link.close();
      return answer;
    });

Map<String, int> _genreCounts(
  List<LibraryItem> items,
  DiscoveryMediaType mediaType,
) {
  final counts = <String, int>{};
  final lists = mediaType == DiscoveryMediaType.movie
      ? [for (final item in items.whereType<Movie>()) item.genres]
      : [for (final item in items.whereType<Series>()) item.genres];
  for (final genres in lists) {
    for (final genre in {
      for (final name in genres)
        if (name.trim().isNotEmpty) name.trim().toLowerCase(),
    }) {
      counts[genre] = (counts[genre] ?? 0) + 1;
    }
  }
  return counts;
}

typedef DiscoverGenreShelf = ({
  DiscoveryMediaType mediaType,
  DiscoveryFacet facet,
});

final discoverGenreShelvesProvider = FutureProvider.autoDispose
    .family<List<DiscoverGenreShelf>, String>((ref, instanceId) async {
      final libraries = becauseLibraries(ref.watch(scopeProvider));
      final reads = [
        for (final (libraryId, mediaType) in libraries)
          (
            mediaType,
            ref.watch(discoverGenresProvider((instanceId, mediaType)).future),
            libraryId,
          ),
      ];
      final found = <(DiscoverGenreShelf, int)>[];
      for (final (mediaType, genresRead, libraryId) in reads) {
        final genres = await genresRead;
        if (genres is! Ok<List<DiscoveryFacet>, ServiceFailure>) continue;
        if (genres.value.isEmpty) continue;
        final held = await ref.watch(
          discoverHeldProvider((libraryId: libraryId, mediaType: mediaType))
              .future,
        );
        if (held is! Ok<DiscoverHeld, ServiceFailure>) continue;
        for (final facet in genres.value) {
          final count = held.value.genres[facet.name.trim().toLowerCase()];
          if (count != null && count > 0) {
            found.add(((mediaType: mediaType, facet: facet), count));
          }
        }
      }
      found.sort((a, b) {
        final byCount = b.$2.compareTo(a.$2);
        if (byCount != 0) return byCount;
        final byName = a.$1.facet.name.compareTo(b.$1.facet.name);
        return byName != 0
            ? byName
            : a.$1.mediaType.index.compareTo(b.$1.mediaType.index);
      });
      return [
        for (final (shelf, _) in found.take(discoverGenreShelfLimit)) shelf,
      ];
    });
