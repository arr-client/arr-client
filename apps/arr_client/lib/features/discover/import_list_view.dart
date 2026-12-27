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
import 'collection_shelf_rail.dart';
import 'discover_data.dart';
import 'discover_rail_view.dart'
    show DiscoverRailEmpty, DiscoverRailFailed, DiscoverRailSkeleton;
import 'import_list_data.dart';

const importListButtonHeight = 48.0;

PosterChip? importListStatusChip(
  AppLocalizations strings,
  MovieStatus status,
) => switch (status) {
  MovieStatus.tba => PosterChip(
    icon: Icons.hourglass_empty,
    label: strings.searchMovieTba,
  ),
  MovieStatus.announced => PosterChip(
    icon: Icons.campaign_outlined,
    label: strings.searchMovieAnnounced,
  ),
  MovieStatus.inCinemas => PosterChip(
    icon: Icons.theaters_outlined,
    label: strings.searchMovieInCinemas,
  ),
  MovieStatus.released => PosterChip(
    icon: Icons.event_available_outlined,
    label: strings.searchMovieReleased,
  ),
  MovieStatus.deleted || MovieStatus.unknown => null,
};

String? importListReason(AppLocalizations strings, AddCandidate movie) {
  final year = movie.year;
  final rating = movie.facts.rating?.toStringAsFixed(1);
  if (year != null && rating != null) {
    return strings.discoverImportListsReasonRated(year, rating);
  }
  if (rating != null) return strings.discoverImportListsRatedOnly(rating);
  return year?.toString();
}

class ImportListMoviesBody extends ConsumerWidget {
  const ImportListMoviesBody({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RefreshIndicator(
    onRefresh: () async {
      if (offersCollectionShelf(ref.read(scopeProvider), instanceId)) {
        unawaited(
          ref.read(collectionShelfProvider(instanceId).notifier).reload(),
        );
      }
      await ref.read(importListRailProvider(instanceId).notifier).reload();
    },
    child: CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverSafeArea(
          top: false,
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CollectionShelfRail(libraryId: instanceId),
                ImportListMoviesRail(instanceId: instanceId),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class ImportListMoviesRail extends ConsumerWidget {
  const ImportListMoviesRail({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final rail = ref.watch(importListRailProvider(instanceId));
    final notifier = ref.read(importListRailProvider(instanceId).notifier);
    final title = strings.discoverImportListsTitle;
    final note = strings.discoverImportListsNote;
    final shelf = rail.shelf;
    final Widget content;
    if (shelf == null) {
      content = rail.failure != null && !rail.reading
          ? DiscoverRailFailed(
              title: title,
              note: note,
              failure: rail.failure!,
              onRetry: () => unawaited(notifier.reload()),
            )
          : DiscoverRailSkeleton(title: title, note: note);
    } else if (rail.shown.isEmpty) {
      content = _Empty(
        title: title,
        note: note,
        message: shelf.inLibrary > 0
            ? strings.discoverImportListsAllHeld
            : switch (rail.emptyReason) {
                ImportListEmptyReason.noLists =>
                  strings.discoverImportListsNoLists,
                ImportListEmptyReason.notFilled =>
                  strings.discoverImportListsNotFilled,
                ImportListEmptyReason.unknown =>
                  strings.discoverImportListsNoReason,
              },
        onOpen: () => unawaited(
          context.push<void>(instanceImportListsLocation(instanceId)),
        ),
      );
    } else {
      final now = ref.read(clockProvider)();
      final stale = rail.staleSince(now);
      final movies = rail.shown;
      final artwork = ref
          .watch(scopeProvider)
          ?.instance(instanceId)
          ?.context
          .artwork;
      content = PosterRail(
        title: title,
        itemCount: movies.length,
        readAt: stale,
        withReason: true,
        note: stale == null
            ? note
            : '$note ${strings.discoverImportListsStale}',
        extraHeight: PosterCard.gap + importListButtonHeight,
        itemBuilder: (context, index, width) => _Entry(
          key: ValueKey(movies[index].externalIds.tmdbId),
          instanceId: instanceId,
          movie: movies[index],
          width: width,
          artwork: artwork,
          index: index,
          count: movies.length,
          enabled: stale == null,
        ),
      );
    }
    return Padding(padding: const EdgeInsets.only(top: 16), child: content);
  }
}

class _Empty extends StatelessWidget {
  const _Empty({
    required this.title,
    required this.note,
    required this.message,
    required this.onOpen,
  });

  final String title;
  final String note;
  final String message;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DiscoverRailEmpty(title: title, note: note, message: message),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: PosterRail.margin),
          child: TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(48, importListButtonHeight),
            ),
            onPressed: onOpen,
            child: Text(strings.discoverImportListsOpen),
          ),
        ),
      ],
    );
  }
}

class _Entry extends ConsumerWidget {
  const _Entry({
    required this.instanceId,
    required this.movie,
    required this.width,
    required this.artwork,
    required this.index,
    required this.count,
    required this.enabled,
    super.key,
  });

  final String instanceId;
  final AddCandidate movie;
  final double width;
  final ArtworkLoader? artwork;
  final int index;
  final int count;
  final bool enabled;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final router = GoRouter.of(context);
    await router.push<void>(
      addLocation,
      extra: AddRequest(movie, artworkInstanceId: instanceId),
    );
    if (!context.mounted) return;
    ref.invalidate(
      discoverLibraryProvider((instanceId, DiscoveryMediaType.movie)),
    );
    unawaited(ref.read(importListRailProvider(instanceId).notifier).reload());
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PosterCard(
          kind: MediaKind.movie,
          images: movie.images,
          artwork: artwork,
          title: movie.title,
          width: width,
          reason: importListReason(strings, movie),
          hint: strings.discoverNotInLibrary,
          chip: importListStatusChip(strings, movie.facts.movieStatus),
          index: index,
          count: count,
          onTap: enabled ? () => unawaited(_add(context, ref)) : null,
        ),
        const SizedBox(height: PosterCard.gap),
        SizedBox(
          width: width,
          height: importListButtonHeight,
          child: Semantics(
            button: true,
            enabled: enabled,
            label: enabled
                ? strings.discoverAddLabel(movie.title)
                : '${strings.discoverAddLabel(movie.title)}. '
                      '${strings.discoverImportListsAddOff}',
            excludeSemantics: true,
            onTap: enabled ? () => unawaited(_add(context, ref)) : null,
            child: FilledButton.tonal(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, importListButtonHeight),
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              onPressed: enabled ? () => unawaited(_add(context, ref)) : null,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(strings.discoverAdd, maxLines: 1),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
