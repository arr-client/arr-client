library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/today.dart';
import '../statistics/totals_block.dart';
import 'library_numbers_logic.dart';
import 'library_suggestions.dart';

class LibraryNumbersCard extends ConsumerWidget {
  const LibraryNumbersCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final answers = ref.watch(libraryHeldProvider);
    final seed = tonightSeed(ref.watch(todayProvider));
    final numbers = libraryNumbers(answers, seed);
    if (numbers.tiles.isEmpty) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    final margin = pageMargin(context);
    final theme = Theme.of(context);
    final watch = _watchLine(context, numbers);
    final size = numbers.sizeOnDisk;
    final fact = numbers.fact;
    return Padding(
      key: const ValueKey('library-numbers'),
      padding: const EdgeInsets.only(top: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsetsDirectional.symmetric(horizontal: margin),
            child: SectionHeading(strings.homeNumbersHeading, maxLines: 6),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: EdgeInsetsDirectional.symmetric(horizontal: margin),
            child: StatTileGrid(
              tiles: [
                for (final tile in numbers.tiles)
                  _NumberTileView(
                    key: ValueKey(('number', tile.kind)),
                    tile: tile,
                    onOpen: () => unawaited(
                      context.push<void>(
                        instanceStatisticsLocation(tile.instanceId),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (watch != null || size != null || fact != null)
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(margin, 12, margin, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (watch != null)
                    Text(
                      watch,
                      key: const ValueKey('library-numbers-watch'),
                      style: theme.textTheme.bodyLarge,
                    ),
                  if (size != null)
                    Text(
                      strings.homeNumbersSize(formatBytes(context, size)),
                      key: const ValueKey('library-numbers-size'),
                      style: theme.textTheme.bodyLarge,
                    ),
                  if (fact != null) ...[
                    if (watch != null || size != null)
                      const SizedBox(height: 8),
                    Text(
                      _factLine(context, fact),
                      key: const ValueKey('library-numbers-fact'),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

String? _watchLine(BuildContext context, LibraryNumbers numbers) {
  final time = numbers.watchTime;
  if (time == null) return null;
  final strings = AppLocalizations.of(context);
  final days = (time.inMinutes / Duration.minutesPerDay).round();
  if (days >= 1) {
    return numbers.watchAtLeast
        ? strings.homeNumbersDaysAtLeast(days)
        : strings.homeNumbersDaysAbout(days);
  }
  final hours = (time.inMinutes / Duration.minutesPerHour).ceil();
  return numbers.watchAtLeast
      ? strings.homeNumbersHoursAtLeast(hours)
      : strings.homeNumbersHoursAbout(hours);
}

String _factLine(BuildContext context, NumbersFact fact) {
  final strings = AppLocalizations.of(context);
  return switch (fact.kind) {
    FactKind.longestSeries => strings.homeNumbersFactSeries(
      fact.title,
      fact.value,
    ),
    FactKind.oldestFilm => strings.homeNumbersFactFilm(
      fact.title,
      '${fact.value}',
    ),
    FactKind.mostAlbums => strings.homeNumbersFactAlbums(
      fact.title,
      fact.value,
    ),
    FactKind.mostBooks => strings.homeNumbersFactBooks(fact.title, fact.value),
  };
}

class _NumberTileView extends StatelessWidget {
  const _NumberTileView({required this.tile, required this.onOpen, super.key});

  final NumberTile tile;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final (tone, icon, label) = switch (tile.kind) {
      NumberKind.movies => (
        ItemState.downloading,
        Icons.movie_outlined,
        strings.homeNumbersMovies,
      ),
      NumberKind.shows => (
        ItemState.unreleased,
        Icons.tv,
        strings.homeNumbersShows,
      ),
      NumberKind.albums => (
        ItemState.partial,
        Icons.album_outlined,
        strings.homeNumbersAlbums,
      ),
      NumberKind.books => (
        ItemState.downloaded,
        Icons.menu_book_outlined,
        strings.homeNumbersBooks,
      ),
    };
    return StatTile(
      tone: tone,
      icon: icon,
      label: label,
      value: tile.count,
      detail: tile.services > 1
          ? strings.homeNumbersAcross(tile.services)
          : strings.homeNumbersOn(tile.instanceName),
      open: onOpen,
      hint: strings.homeNumbersOpen(tile.instanceName),
    );
  }
}
