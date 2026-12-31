library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../calendar/today.dart';
import 'discover_data.dart';

const discoverRailLimit = 20;

const discoverRailStale = Duration(minutes: 15);

const discoverRailCategories = [
  DiscoveryCategory.trending,
  DiscoveryCategory.popularMovies,
  DiscoveryCategory.popularSeries,
  DiscoveryCategory.upcomingMovies,
  DiscoveryCategory.upcomingSeries,
];

typedef DiscoverRailKey = (String instanceId, DiscoveryCategory category);

typedef DiscoverGenresKey = (String instanceId, DiscoveryMediaType mediaType);

final class DiscoverRail {
  const DiscoverRail({
    this.titles,
    this.readAt,
    this.reading = false,
    this.failure,
    this.withheld = 0,
  });

  final List<DiscoveryTitle>? titles;

  final int withheld;

  final DateTime? readAt;

  final bool reading;

  final ServiceFailure? failure;

  bool get unread => titles == null;

  DiscoverRail loading() =>
      DiscoverRail(titles: titles, readAt: readAt, reading: true);

  DiscoverRail failed(ServiceFailure failure) =>
      DiscoverRail(titles: titles, readAt: readAt, failure: failure);

  DateTime? staleSince(DateTime now) {
    final at = readAt;
    if (titles == null || at == null) return null;
    if (failure != null || now.difference(at) > discoverRailStale) return at;
    return null;
  }
}

class DiscoverReload extends Notifier<int> {
  @override
  int build() => 0;

  void again() => state++;
}

final discoverReloadProvider = NotifierProvider<DiscoverReload, int>(
  DiscoverReload.new,
);

final discoverRailProvider =
    NotifierProvider.family<
      DiscoverRailNotifier,
      DiscoverRail,
      DiscoverRailKey
    >(DiscoverRailNotifier.new);

class DiscoverRailNotifier extends Notifier<DiscoverRail> {
  DiscoverRailNotifier(this.key);

  final DiscoverRailKey key;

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
        ?.instance(key.$1)
        ?.capability(CapabilityKind.discovery);
    if (provider == null) {
      state = state.failed(const NotFound());
      return;
    }
    Result<ResultPage<DiscoveryTitle>, ServiceFailure> answer;
    try {
      answer = await provider.discover(key.$2);
    } on Object {
      answer = const Err(MalformedResponse());
    }
    if (!ref.mounted || round != _round) return;
    state = switch (answer) {
      Ok(:final value) => DiscoverRail(
        titles: value.items.take(discoverRailLimit).toList(),
        readAt: ref.read(clockProvider)(),
      ),
      Err(:final error) => state.failed(error),
    };
  }
}

typedef GenresAnswer = Result<List<DiscoveryFacet>, ServiceFailure>;

final discoverGenresProvider = FutureProvider.autoDispose
    .family<GenresAnswer, DiscoverGenresKey>((ref, key) async {
      final link = ref.keepAlive();
      final timer = Timer(ref.read(discoverCacheTtlProvider), link.close);
      ref.onDispose(timer.cancel);
      final provider = ref
          .read(scopeProvider)
          ?.instance(key.$1)
          ?.capability(CapabilityKind.discovery);
      if (provider == null) {
        link.close();
        return const Err(NotFound());
      }
      final GenresAnswer answer;
      try {
        answer = await provider.genres(key.$2);
      } on Object {
        link.close();
        return const Err(MalformedResponse());
      }
      if (answer is Err) link.close();
      return answer;
    });

enum TitleStanding { available, partly, requested }

TitleStanding? standingOf(DiscoveryTitle title) {
  if (title.availability == Availability.available) {
    return TitleStanding.available;
  }
  if (title.availability == Availability.partial) return TitleStanding.partly;
  if (title.availability == Availability.pending ||
      title.availability == Availability.processing ||
      title.requestStatus == RequestStatus.pending ||
      title.requestStatus == RequestStatus.approved) {
    return TitleStanding.requested;
  }
  return null;
}
