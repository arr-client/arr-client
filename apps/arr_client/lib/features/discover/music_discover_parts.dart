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
import 'music_discover_data.dart';

const musicTarget = 48.0;

EdgeInsetsGeometry musicMargin(BuildContext context) =>
    ListTileTheme.of(context).contentPadding ?? EdgeInsets.zero;

class MusicSearchEntry extends StatelessWidget {
  const MusicSearchEntry({required this.onOpen, super.key});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: musicMargin(context).add(const EdgeInsets.only(top: 16)),
      child: Semantics(
        button: true,
        label: strings.musicDiscoverSearch,
        excludeSemantics: true,
        onTap: onOpen,
        child: Material(
          color: scheme.surfaceContainerHigh,
          shape: const StadiumBorder(),
          child: InkWell(
            onTap: onOpen,
            customBorder: const StadiumBorder(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: musicTarget),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(Icons.search, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        strings.musicDiscoverSearch,
                        style: Theme.of(context).textTheme.bodyLarge
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MusicHeading extends StatelessWidget {
  const MusicHeading({required this.title, this.note, super.key});

  final String title;

  final String? note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = note;
    return Padding(
      padding: musicMargin(context).add(const EdgeInsets.only(top: 24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: CinemaText.railHeading(context)),
          ),
          if (text != null)
            Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

class MusicNotice extends StatelessWidget {
  const MusicNotice({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
    this.failure,
    this.staleSince,
    super.key,
  });

  final String message;

  final ServiceFailure? failure;

  final DateTime? staleSince;

  final String retryLabel;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final stamp = staleSince;
    final cause = failure;
    return Padding(
      padding: musicMargin(context).add(const EdgeInsets.only(top: 8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (stamp != null) ReadStamp(readAt: stamp),
          Semantics(
            liveRegion: true,
            child: Text(
              cause == null
                  ? message
                  : '$message ${failureMessage(context, cause)}',
            ),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              minimumSize: const Size(musicTarget, musicTarget),
            ),
            child: Text(
              UiLocalizations.of(context).retry,
              semanticsLabel: retryLabel,
            ),
          ),
        ],
      ),
    );
  }
}

class MusicSkeleton extends StatelessWidget {
  const MusicSkeleton({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final width = PosterCard.widthFor(MediaQuery.sizeOf(context).width);
    final fill = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Semantics(
      liveRegion: true,
      label: label,
      child: ExcludeSemantics(
        child: Padding(
          padding: musicMargin(context).add(const EdgeInsets.only(top: 12)),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: Row(
              children: [
                for (var i = 0; i < 4; i++)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: SizedBox.square(
                      dimension: width,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: fill,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MusicGenres extends StatelessWidget {
  const MusicGenres({
    required this.instanceId,
    required this.library,
    required this.onRetry,
    super.key,
  });

  final String instanceId;

  final AsyncValue<Result<MusicLibrary, ServiceFailure>> library;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final heading = MusicHeading(
      title: strings.musicGenresHeading,
      note: strings.musicGenresNote,
    );
    switch (library) {
      case AsyncData(value: Ok(:final value)):
        final artists = value.artists;
        final genres = genresOf(artists);
        if (genres.isEmpty && value.staleSince == null) {
          return const SizedBox.shrink();
        }
        final shown = genres.take(genreChipLimit).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading,
            if (value.staleSince != null)
              MusicNotice(
                message: strings.musicLibraryOld,
                staleSince: value.staleSince,
                retryLabel: strings.musicRetryGenres,
                onRetry: onRetry,
              ),
            Padding(
              padding: musicMargin(context).add(const EdgeInsets.only(top: 8)),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final genre in shown)
                    MusicGenreChip(
                      instanceId: instanceId,
                      genre: genre,
                      covers: genreCovers(artists, genre.name),
                    ),
                ],
              ),
            ),
            if (genres.length > shown.length)
              Padding(
                padding: musicMargin(context)
                    .add(const EdgeInsets.only(top: 4)),
                child: Text(
                  strings.musicGenresCapped(shown.length, genres.length),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        );
      case AsyncData(value: Err(:final error)):
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading,
            MusicNotice(
              message: strings.musicLibraryFailed,
              failure: error,
              retryLabel: strings.musicRetryGenres,
              onRetry: onRetry,
            ),
          ],
        );
      case AsyncError():
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading,
            MusicNotice(
              message: strings.musicLibraryFailed,
              failure: const MalformedResponse(),
              retryLabel: strings.musicRetryGenres,
              onRetry: onRetry,
            ),
          ],
        );
      case _:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading,
            MusicSkeleton(label: strings.musicLoadingGenres),
          ],
        );
    }
  }
}

const genreTileWidth = 156.0;

const genreMosaicHeight = 64.0;

class MusicGenreChip extends ConsumerWidget {
  const MusicGenreChip({
    required this.instanceId,
    required this.genre,
    this.covers = const [],
    super.key,
  });

  final String instanceId;

  final Genre genre;

  final List<List<MediaImage>> covers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final artwork = ref
        .watch(scopeProvider)
        ?.instance(instanceId)
        ?.context
        .artwork;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return Semantics(
      button: true,
      label: strings.musicGenreChipLabel(genre.name, genre.count),
      excludeSemantics: true,
      child: SizedBox(
        width: genreTileWidth,
        child: Material(
          color: scheme.secondaryContainer,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => unawaited(
              context.push<void>(
                serviceDiscoverGenreLocation(instanceId, genre.name),
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: musicTarget),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: genreMosaicHeight,
                    child: Row(
                      children: [
                        for (var slot = 0; slot < genreCoverCount; slot++)
                          Expanded(
                            child: slot < covers.length
                                ? ArtworkPoster(
                                    key: ValueKey(('cover', slot)),
                                    kind: MediaKind.artist,
                                    images: covers[slot],
                                    artwork: artwork,
                                    width: genreTileWidth / genreCoverCount,
                                  )
                                : ColoredBox(
                                    color: scheme.surfaceContainerHighest,
                                    child: ExcludeSemantics(
                                      child: Icon(
                                        Icons.album_outlined,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          genre.name,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                        Text(
                          strings.musicGenreTileArtists(genre.count),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MusicEmpty extends StatelessWidget {
  const MusicEmpty({required this.library, required this.onSearch, super.key});

  final AsyncValue<Result<MusicLibrary, ServiceFailure>> library;

  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final empty = switch (library) {
      AsyncData(value: Ok(:final value)) =>
        value.artists.isEmpty && value.staleSince == null,
      _ => false,
    };
    if (!empty) return const SizedBox.shrink();
    return Padding(
      padding: musicMargin(context).add(const EdgeInsets.only(top: 24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppLocalizations.of(context).musicDiscoverEmpty),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: onSearch,
            icon: const Icon(Icons.search),
            label: Text(AppLocalizations.of(context).musicDiscoverEmptySearch),
            style: FilledButton.styleFrom(
              minimumSize: const Size(musicTarget, musicTarget),
            ),
          ),
        ],
      ),
    );
  }
}
