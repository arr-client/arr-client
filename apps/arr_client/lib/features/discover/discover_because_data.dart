library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../calendar/today.dart';
import 'discover_rails_data.dart';

typedef DiscoverBecauseKey = ({
  String discoveryId,
  String libraryId,
  DiscoveryMediaType mediaType,
});

final class DiscoverBecause {
  const DiscoverBecause({
    this.entries,
    this.readAt,
    this.reading = false,
    this.failure,
  });

  final List<DiscoveryEntry>? entries;

  final DateTime? readAt;

  final bool reading;

  final ServiceFailure? failure;

  DiscoverBecause loading() =>
      DiscoverBecause(entries: entries, readAt: readAt, reading: true);

  DiscoverBecause failed(ServiceFailure failure) =>
      DiscoverBecause(entries: entries, readAt: readAt, failure: failure);

  DateTime? staleSince(DateTime now) {
    final at = readAt;
    if (entries == null || at == null) return null;
    if (failure != null || now.difference(at) > discoverRailStale) return at;
    return null;
  }
}

List<(String libraryId, DiscoveryMediaType mediaType)> becauseLibraries(
  ProfileScope? scope,
) {
  if (scope == null) return const [];
  final found = <DiscoveryMediaType, String>{};
  for (final (active, _) in scope.providers(CapabilityKind.library)) {
    final type = switch (active.module.descriptor.category) {
      ModuleCategory.movies => DiscoveryMediaType.movie,
      ModuleCategory.series => DiscoveryMediaType.series,
      _ => null,
    };
    if (type != null) found.putIfAbsent(type, () => active.instance.id);
  }
  return [
    for (final type in DiscoveryMediaType.values)
      if (found[type] case final id?) (id, type),
  ];
}

final discoverBecauseProvider =
    NotifierProvider.family<
      DiscoverBecauseNotifier,
      DiscoverBecause,
      DiscoverBecauseKey
    >(DiscoverBecauseNotifier.new);

class DiscoverBecauseNotifier extends Notifier<DiscoverBecause> {
  DiscoverBecauseNotifier(this.key);

  final DiscoverBecauseKey key;

  var _round = 0;

  @override
  DiscoverBecause build() {
    ref.listen(discoverReloadProvider, (_, _) => unawaited(reload()));
    Future.microtask(reload);
    return const DiscoverBecause(reading: true);
  }

  Future<void> reload() async {
    if (!ref.mounted) return;
    final round = ++_round;
    state = state.loading();
    final scope = ref.read(scopeProvider);
    final discovery = scope?.instance(key.discoveryId);
    final provider = discovery?.capability(CapabilityKind.discovery);
    final library = scope
        ?.instance(key.libraryId)
        ?.capability(CapabilityKind.library);
    if (provider == null || library == null) {
      state = state.failed(const NotFound());
      return;
    }
    ServiceResult<List<DiscoveryEntry>> read() async {
      final List<LibraryItem> items;
      switch (await library.list()) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          items = value;
      }
      final held = key.mediaType == DiscoveryMediaType.movie
          ? libraryOfMovies(items)
          : libraryOfSeries(items);
      final seeds = pickSeeds(held.seeds);
      if (seeds.isEmpty) return const Ok([]);
      final source = ProviderDiscoverySource(
        provider,
        mediaType: key.mediaType,
      );
      final answer = await source.load(
        DiscoveryShelfSpec(
          id: 'because-you-have',
          kind: DiscoveryShelfKind.becauseYouHave,
          seeds: seeds,
        ),
      );
      return switch (answer) {
        Ok(:final value) => Ok(notHeld(value, held.holdings)),
        Err(:final error) => Err(error),
      };
    }

    Result<List<DiscoveryEntry>, ServiceFailure> answer;
    try {
      answer = await read();
    } on Object {
      answer = const Err(MalformedResponse());
    }
    if (!ref.mounted || round != _round) return;
    state = switch (answer) {
      Ok(:final value) => DiscoverBecause(
        entries: value,
        readAt: ref.read(clockProvider)(),
      ),
      Err(:final error) => state.failed(error),
    };
  }
}
