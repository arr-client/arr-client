library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/today.dart';
import '../search/add_request.dart';
import 'collection_shelf_data.dart';
import 'discover_rail_view.dart' show DiscoverRailFailed, DiscoverRailSkeleton;
import 'discover_rails_data.dart';

PosterChip? collectionChip(AppLocalizations strings, MovieStatus status) =>
    switch (status) {
      MovieStatus.tba || MovieStatus.announced => PosterChip(
        icon: Icons.schedule,
        label: strings.discoverFinishCollectionNotReleased,
      ),
      MovieStatus.inCinemas => PosterChip(
        icon: Icons.theaters_outlined,
        label: strings.searchMovieInCinemas,
      ),
      MovieStatus.released ||
      MovieStatus.deleted ||
      MovieStatus.unknown => null,
    };

String collectionReason(AppLocalizations strings, CollectionGap gap) {
  final year = gap.next.year;
  return year == null
      ? strings.discoverFinishCollectionReason(
          gap.collectionTitle,
          gap.held,
          gap.total,
        )
      : strings.discoverFinishCollectionReasonYear(
          year,
          gap.collectionTitle,
          gap.held,
          gap.total,
        );
}

class CollectionShelfRail extends ConsumerWidget {
  const CollectionShelfRail({
    required this.libraryId,
    this.provider,
    this.artworkId,
    super.key,
  });

  final String libraryId;

  final DiscoveryProvider? provider;

  final String? artworkId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offered = ref.watch(
      scopeProvider.select((scope) => offersCollectionShelf(scope, libraryId)),
    );
    if (!offered) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    final rail = ref.watch(collectionShelfProvider(libraryId));
    final title = strings.discoverRailFinishCollection;
    final note = strings.discoverFinishCollectionNote;
    final gaps = rail.gaps;
    final Widget content;
    if (gaps == null) {
      content = rail.failure != null && !rail.reading
          ? DiscoverRailFailed(
              title: title,
              note: note,
              failure: rail.failure!,
              onRetry: () => unawaited(
                ref.read(collectionShelfProvider(libraryId).notifier).reload(),
              ),
            )
          : DiscoverRailSkeleton(title: title, note: note);
    } else if (gaps.isEmpty) {
      return const SizedBox.shrink();
    } else {
      final now = ref.read(clockProvider)();
      final artwork = ref
          .watch(scopeProvider)
          ?.instance(artworkId ?? libraryId)
          ?.context
          .artwork;
      content = PosterRail(
        title: title,
        note: note,
        itemCount: gaps.length,
        readAt: rail.staleSince(now),
        withReason: true,
        itemBuilder: (context, index, width) {
          final gap = gaps[index];
          return PosterCard(
            key: ValueKey(gap.next.tmdbId),
            kind: MediaKind.movie,
            images: gap.next.images,
            artwork: artwork,
            title: gap.next.title,
            width: width,
            reason: collectionReason(strings, gap),
            chip: collectionChip(strings, gap.next.status),
            index: index,
            count: gaps.length,
            onTap: () => unawaited(_open(context, ref, gap)),
          );
        },
      );
    }
    return Padding(padding: const EdgeInsets.only(top: 16), child: content);
  }

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    CollectionGap gap,
  ) async {
    final movie = gap.next;
    final titlePages = provider;
    final router = GoRouter.of(context);
    if (titlePages != null) {
      final route = titlePages.detailRoute(
        DiscoveryTitle(
          tmdbId: movie.tmdbId,
          mediaType: DiscoveryMediaType.movie,
          title: movie.title,
          availability: Availability.unknown,
          availability4k: Availability.unknown,
        ),
      );
      await router.push<void>(route.location);
      if (context.mounted) ref.read(discoverReloadProvider.notifier).again();
      return;
    }
    await router.push<void>(
      addLocation,
      extra: AddRequest(
        AddCandidate(
          kind: MediaKind.movie,
          title: movie.title,
          externalIds: ExternalIds(tmdbId: movie.tmdbId),
          year: movie.year,
          images: movie.images,
          facts: CandidateFacts(movieStatus: movie.status),
        ),
        artworkInstanceId: libraryId,
      ),
    );
    if (!context.mounted) return;
    unawaited(ref.read(collectionShelfProvider(libraryId).notifier).reload());
  }
}
