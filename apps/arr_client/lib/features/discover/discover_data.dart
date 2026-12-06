library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

const discoverCacheTtl = Duration(minutes: 15);

typedef ShelfAnswer = Result<List<DiscoveryEntry>, ServiceFailure>;

typedef ShelfKey = (DiscoverySource source, DiscoveryShelfSpec spec);

final discoverCacheTtlProvider = Provider<Duration>((ref) => discoverCacheTtl);

final discoverySourceProvider = Provider<DiscoverySource?>((ref) {
  final scope = ref.watch(scopeProvider);
  final found = scope?.providers(CapabilityKind.discovery).firstOrNull;
  if (found == null) return null;
  return ProviderDiscoverySource(
    found.$2,
    requests: found.$1.capability(CapabilityKind.request),
  );
});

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
