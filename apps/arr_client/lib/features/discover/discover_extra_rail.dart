library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/today.dart';
import 'discover_because_data.dart';
import 'discover_extra_data.dart';
import 'discover_rail_view.dart';
import 'discover_rails_data.dart';
import 'hidden_titles_data.dart';

class DiscoverExtraRail extends ConsumerWidget {
  const DiscoverExtraRail({
    required this.instanceId,
    required this.provider,
    required this.mediaType,
    this.order,
    this.facet,
    this.libraryId,
    super.key,
  });

  final String instanceId;

  final DiscoveryProvider provider;

  final DiscoveryMediaType mediaType;

  final DiscoveryOrder? order;

  final DiscoveryFacet? facet;

  final String? libraryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final movies = mediaType == DiscoveryMediaType.movie;
    final now = ref.read(clockProvider)();
    final key = (
      instanceId: instanceId,
      mediaType: mediaType,
      order: order,
      facet: facet,
      day: dayOf(now),
    );
    final rail = ref.watch(discoverExtraShownProvider(key));
    final held = libraryId == null
        ? null
        : ref.watch(
            discoverHeldProvider((libraryId: libraryId!, mediaType: mediaType)),
          );
    final title = switch ((order, facet)) {
      (DiscoveryOrder.topRated, _) =>
        movies
            ? strings.discoverRailTopRatedMovies
            : strings.discoverRailTopRatedSeries,
      (DiscoveryOrder.justReleased, _) =>
        movies
            ? strings.discoverRailJustReleasedMovies
            : strings.discoverRailJustReleasedSeries,
      (_, final facet?) =>
        movies
            ? strings.discoverRailGenreMovies(facet.name)
            : strings.discoverRailGenreSeries(facet.name),
      _ => '',
    };
    final note = switch (order) {
      DiscoveryOrder.topRated => strings.discoverTopRatedNote(
        rankedMinimumVotes,
      ),
      DiscoveryOrder.justReleased => strings.discoverJustReleasedNote(
        justReleasedDays,
      ),
      null => strings.discoverGenreShelfNote,
    };
    final titles = rail.titles;
    if (titles == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: rail.failure != null && !rail.reading
            ? DiscoverRailFailed(
                title: title,
                note: note,
                failure: rail.failure!,
                onRetry: () => unawaited(
                  ref.read(discoverExtraProvider(key).notifier).reload(),
                ),
              )
            : DiscoverRailSkeleton(title: title, note: note),
      );
    }
    if (held != null && !held.hasValue && !held.hasError) {
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: DiscoverRailSkeleton(title: title, note: note),
      );
    }
    final holdings = switch (held?.value) {
      Ok(:final value) => value.holdings,
      _ => const DiscoveryHoldings(),
    };
    final shown = [
      for (final entry in titles)
        if (!holdings.holds(_entryOf(entry))) entry,
    ].take(discoverRailLimit).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    final seeAll = facet;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: DiscoverTitleRail(
        instanceId: instanceId,
        provider: provider,
        title: title,
        note: note,
        titles: shown,
        readAt: rail.staleSince(now),
        upcoming: order == DiscoveryOrder.justReleased,
        onSeeAll: seeAll == null
            ? null
            : () => unawaited(
                context.push<void>(
                  provider.facetRoute(mediaType, seeAll).location,
                ),
              ),
      ),
    );
  }
}

DiscoveryEntry _entryOf(DiscoveryTitle title) => DiscoveryEntry(
  tmdbId: title.tmdbId,
  mediaType: title.mediaType,
  title: title.title,
  tvdbId: title.tvdbId,
  year: title.year,
);

List<Widget> discoverExtraSections(
  ProfileScope? scope,
  String instanceId,
  DiscoveryProvider provider,
) {
  final libraries = {
    for (final (id, type) in becauseLibraries(scope)) type: id,
  };
  return [
    if (discoverRanks(provider))
      for (final order in DiscoveryOrder.values)
        for (final type in DiscoveryMediaType.values)
          DiscoverExtraRail(
            key: ValueKey((instanceId, order, type)),
            instanceId: instanceId,
            provider: provider,
            mediaType: type,
            order: order,
            libraryId: libraries[type],
          ),
    for (var slot = 0; slot < discoverGenreShelfLimit; slot++)
      DiscoverGenreSlot(
        key: ValueKey((instanceId, 'genre-slot', slot)),
        instanceId: instanceId,
        provider: provider,
        slot: slot,
      ),
  ];
}

class DiscoverGenreSlot extends ConsumerWidget {
  const DiscoverGenreSlot({
    required this.instanceId,
    required this.provider,
    required this.slot,
    super.key,
  });

  final String instanceId;

  final DiscoveryProvider provider;

  final int slot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shelves = ref.watch(discoverGenreShelvesProvider(instanceId)).value;
    if (shelves == null || slot >= shelves.length) {
      return const SizedBox.shrink();
    }
    final shelf = shelves[slot];
    final libraries = {
      for (final (id, type) in becauseLibraries(ref.watch(scopeProvider)))
        type: id,
    };
    return DiscoverExtraRail(
      key: ValueKey((instanceId, shelf.mediaType, shelf.facet)),
      instanceId: instanceId,
      provider: provider,
      mediaType: shelf.mediaType,
      facet: shelf.facet,
      libraryId: libraries[shelf.mediaType],
    );
  }
}
