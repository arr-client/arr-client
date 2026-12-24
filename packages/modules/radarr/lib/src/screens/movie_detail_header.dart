import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/radarr_localizations.dart';
import 'movie_actions.dart';
import 'movie_actions_controller.dart';
import 'movie_detail_controller.dart';
import 'movie_header_parts.dart';

enum MoviePrimary { search, downloading, available, unreleased }

MoviePrimary? moviePrimaryOf(Movie movie, {required bool canSearch}) =>
    switch (movie.state) {
      ItemState.downloading => MoviePrimary.downloading,
      ItemState.downloaded => MoviePrimary.available,
      ItemState.unreleased => MoviePrimary.unreleased,
      ItemState.needsAttention ||
      ItemState.partial ||
      ItemState.unmonitored ||
      ItemState.missing => canSearch ? MoviePrimary.search : null,
    };

MediaImage? _firstOf(List<MediaImage> images, MediaImageType type) =>
    images.where((image) => image.type == type).firstOrNull;

class MovieHeader extends ConsumerWidget {
  const MovieHeader({
    required this.source,
    required this.movie,
    required this.isStale,
    required this.inset,
    super.key,
  });

  final MovieDetailSource source;

  final Movie movie;

  final bool isStale;

  final double inset;

  static bool offersSearch(MovieDetailSource source, Movie movie) =>
      moviePrimaryOf(
        movie,
        canSearch: source.commands.supports(
          CommandAction.search,
          MediaTarget(movie.ref),
        ),
      ) ==
      MoviePrimary.search;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = RadarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final artwork = source.instance.artwork;
    final primary = moviePrimaryOf(
      movie,
      canSearch: source.commands.supports(
        CommandAction.search,
        MediaTarget(movie.ref),
      ),
    );
    final searching = primary == MoviePrimary.search
        ? ref.watch(
            movieActionsProvider(source)
                .select((state) => state.commands[CommandAction.search]?.busy),
          )
        : null;
    final runtime = movie.runtime;
    final facts = [
      if (movie.year case final year?)
        NumberFormat('0', strings.localeName).format(year),
      if (runtime != null) strings.movieMinutes(runtime.inMinutes),
      ?movie.certification,
    ];
    final rating = movie.ratings.firstOrNull;
    final oneDecimal = NumberFormat.decimalPatternDigits(
      locale: strings.localeName,
      decimalDigits: 1,
    );
    final backdropImage = _firstOf(movie.images, MediaImageType.fanart);
    final logoImage = _firstOf(movie.images, MediaImageType.clearlogo);
    final backdrop = backdropImage == null
        ? null
        : artworkImageOf(context, artwork, backdropImage);
    final logo = backdrop == null || logoImage == null
        ? null
        : artworkImageOf(context, artwork, logoImage);
    final quality = movie.fileQuality;
    final action = switch (primary) {
      MoviePrimary.search => TitleAction.button(
        label: strings.movieAutomaticSearch,
        icon: Icons.search,
        onPressed: isStale || (searching ?? false)
            ? null
            : () => unawaited(
                startMovieCommand(context, ref, source, CommandAction.search),
              ),
      ),
      MoviePrimary.downloading => TitleAction.status(
        label: ui.stateDownloading,
        icon: ItemState.downloading.stateIcon,
        tone: ItemState.downloading.tone(context),
      ),
      MoviePrimary.available => TitleAction.status(
        label: quality == null || quality.isEmpty
            ? strings.movieAvailableNow
            : strings.movieAvailableWithQuality(quality),
        icon: ItemState.downloaded.stateIcon,
        tone: ItemState.downloaded.tone(context),
      ),
      MoviePrimary.unreleased => TitleAction.status(
        label: ui.stateUnreleased,
        icon: ItemState.unreleased.stateIcon,
        tone: ItemState.unreleased.tone(context),
      ),
      null => null,
    };
    return TitleHeader(
      title: movie.title,
      backdrop: backdrop,
      logo: logo,
      poster: ArtworkPoster(
        kind: MediaKind.movie,
        images: movie.images,
        artwork: artwork,
        width: TitleHeader.posterWidth,
        title: movie.title,
        full: true,
      ),
      heroTag: ('title-poster', movie.ref),
      bleed: true,
      inset: inset,
      factLine: facts.isEmpty ? null : facts.join(strings.movieSeparator),
      rating: rating == null
          ? null
          : '${strings.movieRating} ${oneDecimal.format(rating.value)}',
      chips: [
        MovieStatusChip(movie.status),
        if (primary == null || primary == MoviePrimary.search)
          ItemStateLine(movie.state),
        if (movie.belowCutoff) const BelowCutoffChip(),
        for (final genre in movie.genres.take(2))
          Chip(visualDensity: VisualDensity.compact, label: Text(genre)),
      ],
      action: action,
    );
  }
}

class MovieSourceLines extends StatelessWidget {
  const MovieSourceLines({
    required this.source,
    required this.movie,
    super.key,
  });

  final MovieDetailSource source;

  final Movie movie;

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (movie.originalLanguage case final language?)
          Text(strings.movieOriginalLanguageLine(language)),
        if (movie.collection case final collection?)
          Text(strings.movieCollectionLine(collection)),
        Text(
          strings.movieOnInstance(source.instance.instance.name),
          style: quiet,
        ),
      ],
    );
  }
}
