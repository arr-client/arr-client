library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

const discoverCacheTtl = Duration(minutes: 15);

typedef ShelfAnswer = Result<List<DiscoveryEntry>, ServiceFailure>;

typedef DiscoverLibrary = ({
  DiscoveryHoldings holdings,
  List<DiscoverySeed> seeds,
});

typedef ShelfKey = (DiscoverySource source, DiscoveryShelfSpec spec);

final discoverCacheTtlProvider = Provider<Duration>((ref) => discoverCacheTtl);

final discoverySourceProvider = Provider<DiscoverySource?>((ref) {
  final scope = ref.watch(scopeProvider);
  final found = scope?.providers(CapabilityKind.discovery).firstOrNull;
  return found == null ? null : ProviderDiscoverySource(found.$2);
});

DiscoverLibrary libraryOfSeries(List<LibraryItem> items) {
  final series = items.whereType<Series>().toList();
  final newestFirst = [...series]
    ..sort((a, b) {
      if (a.monitored != b.monitored) return a.monitored ? -1 : 1;
      final byAdded = (b.addedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
          .compareTo(a.addedAt ?? DateTime.fromMillisecondsSinceEpoch(0));
      return byAdded != 0 ? byAdded : a.sortTitle.compareTo(b.sortTitle);
    });
  return (
    holdings: DiscoveryHoldings(
      tmdbIds: {for (final item in series) ?item.ids.tmdb},
      tvdbIds: {for (final item in series) ?item.ids.tvdb},
    ),
    seeds: [
      for (final item in newestFirst)
        DiscoverySeed(
          title: item.title,
          tmdbId: item.ids.tmdb,
          tvdbId: item.ids.tvdb,
        ),
    ],
  );
}

final discoverLibraryProvider = FutureProvider.autoDispose
    .family<Result<DiscoverLibrary, ServiceFailure>, String>((
      ref,
      instanceId,
    ) async {
      final library = ref
          .watch(scopeProvider)
          ?.instance(instanceId)
          ?.capability(CapabilityKind.library);
      if (library == null) return const Err(NotFound());
      try {
        return switch (await library.list()) {
          Ok(:final value) => Ok(libraryOfSeries(value)),
          Err(:final error) => Err(error),
        };
      } on Object {
        return const Err(MalformedResponse());
      }
    });

final discoverShelfProvider = FutureProvider.autoDispose
    .family<ShelfAnswer, ShelfKey>((ref, key) async {
      final link = ref.keepAlive();
      final timer = Timer(ref.read(discoverCacheTtlProvider), link.close);
      ref.onDispose(timer.cancel);
      final ShelfAnswer answer;
      try {
        answer = await key.$1.load(key.$2);
      } on Object {
        link.close();
        return const Err(MalformedResponse());
      }
      if (answer is Err) link.close();
      return answer;
    });
