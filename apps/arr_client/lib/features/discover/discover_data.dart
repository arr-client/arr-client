library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

const discoverCacheTtl = Duration(minutes: 15);

typedef ShelfAnswer = Result<List<DiscoveryEntry>, ServiceFailure>;

typedef DiscoverLibraryKey = (String instanceId, DiscoveryMediaType mediaType);

typedef ShelfKey = (DiscoverySource source, DiscoveryShelfSpec spec);

final discoverCacheTtlProvider = Provider<Duration>((ref) => discoverCacheTtl);

final discoverySourceProvider =
    Provider.family<DiscoverySource?, DiscoveryMediaType>((ref, mediaType) {
      final scope = ref.watch(scopeProvider);
      final found = scope?.providers(CapabilityKind.discovery).firstOrNull;
      if (found == null) return null;
      return ProviderDiscoverySource(
        found.$2,
        requests: found.$1.capability(CapabilityKind.request),
        mediaType: mediaType,
      );
    });

final discoverLibraryProvider = FutureProvider.autoDispose
    .family<Result<DiscoverLibrary, ServiceFailure>, DiscoverLibraryKey>((
      ref,
      key,
    ) async {
      final (instanceId, mediaType) = key;
      final library = ref
          .watch(scopeProvider)
          ?.instance(instanceId)
          ?.capability(CapabilityKind.library);
      if (library == null) return const Err(NotFound());
      try {
        return switch (await library.list()) {
          Ok(:final value) => Ok(
            mediaType == DiscoveryMediaType.movie
                ? libraryOfMovies(value)
                : libraryOfSeries(value),
          ),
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

typedef FacetsAnswer = Result<List<DiscoveryFacet>, ServiceFailure>;

final discoverFacetsProvider = FutureProvider.autoDispose
    .family<FacetsAnswer, DiscoverySource>((ref, source) async {
      final link = ref.keepAlive();
      final timer = Timer(ref.read(discoverCacheTtlProvider), link.close);
      ref.onDispose(timer.cancel);
      final FacetsAnswer answer;
      try {
        answer = await source.facets();
      } on Object {
        link.close();
        return const Err(MalformedResponse());
      }
      if (answer is Err) link.close();
      return answer;
    });
