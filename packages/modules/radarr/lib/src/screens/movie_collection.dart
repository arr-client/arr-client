import 'dart:async';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/radarr_localizations.dart';
import '../movie_route.dart';
import 'movie_collection_controller.dart';
import 'movie_detail_controller.dart';
import 'movie_detail_sections.dart';

const _target = 48.0;

const _posterWidth = 96.0;

const _tileWidth = 112.0;

const _gap = 12.0;

class MovieCollectionSection extends ConsumerWidget {
  const MovieCollectionSection({
    required this.source,
    required this.movie,
    super.key,
  });

  final MovieDetailSource source;

  final Movie movie;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = movieCollectionKeyOf(source, movie);
    if (key == null) return const SizedBox.shrink();
    final provider = movieCollectionProvider(key);
    final view = ref.watch(provider);
    final strings = RadarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final controller = ref.read(provider.notifier);
    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
        Widget inset(Widget child) => Padding(
          padding: EdgeInsets.symmetric(horizontal: margin),
          child: child,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            inset(MovieSectionHeading(strings.movieCollection)),
            switch (view) {
              ViewLoading() => inset(
                LinearProgressIndicator(semanticsLabel: ui.loading),
              ),
              ViewError(:final failure) => inset(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Text(failureMessage(context, failure)),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(_target, _target),
                      ),
                      onPressed: () => unawaited(controller.refresh()),
                      child: Text(ui.retry),
                    ),
                  ],
                ),
              ),
              ViewData(:final value, :final staleness) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (staleness != null)
                    StaleNotice(
                      staleness: staleness,
                      source: strings.movieCollection,
                      onRetry: () => unawaited(controller.refresh()),
                    ),
                  _Strip(
                    strip: value,
                    movie: movie,
                    source: source,
                    margin: margin,
                  ),
                ],
              ),
            },
          ],
        );
      },
    );
  }
}

class _Strip extends StatelessWidget {
  const _Strip({
    required this.strip,
    required this.movie,
    required this.source,
    required this.margin,
  });

  final CollectionStrip strip;

  final Movie movie;

  final MovieDetailSource source;

  final double margin;

  Future<void> _open(BuildContext context, CollectionEntry entry) async {
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final strings = RadarrLocalizations.of(context);
    final instanceId = source.instance.instance.id;
    var id = entry.movieId;
    if (id == null) {
      switch (await source.collections.libraryMovieId(entry.movie.tmdbId)) {
        case Ok(:final value):
          id = value;
        case Err(error: NotFound()):
          messenger
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(content: Text(strings.collectionMovieNotFound)),
            );
          return;
        case Err(:final error):
          if (!context.mounted) return;
          messenger
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(content: Text(failureMessage(context, error))),
            );
          return;
      }
    }
    await router.push<void>(
      ModuleRoute(instanceId: instanceId, path: movieDetailPath(id)).location,
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    final theme = Theme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final scale = scaler.scale(16) / 16;
    final tileWidth = _tileWidth * scale.clamp(1.0, 2.0);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    if (!strip.listed) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: margin),
        child: Text(strings.movieCollectionUnlisted, style: quiet),
      );
    }
    final hidden = strip.total - strip.entries.length;
    final looks = [
      for (final entry in strip.entries) _Look.of(context, entry, movie.state),
    ];
    final height = looks.fold<double>(
      0,
      (tallest, look) => max(tallest, look.height(context, tileWidth)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: margin),
          child: Semantics(
            header: true,
            child: Text(strip.title, style: theme.textTheme.titleMedium),
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          container: true,
          label: strings.movieCollectionStripLabel(strip.title),
          child: SizedBox(
            height: height,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: margin),
              itemCount: strip.entries.length,
              separatorBuilder: (context, index) => const SizedBox(width: _gap),
              itemBuilder: (context, index) {
                final entry = strip.entries[index];
                return _Tile(
                  entry: entry,
                  look: looks[index],
                  width: tileWidth,
                  artwork: source.instance.artwork,
                  onOpen: entry.current || !entry.movie.inLibrary
                      ? null
                      : () => unawaited(_open(context, entry)),
                );
              },
            ),
          ),
        ),
        if (strip.statesOld)
          Padding(
            padding: EdgeInsets.fromLTRB(margin, 8, margin, 0),
            child: Text(strings.movieCollectionStatesOld, style: quiet),
          ),
        if (hidden > 0)
          Padding(
            padding: EdgeInsets.fromLTRB(margin, 8, margin, 0),
            child: Text(strings.movieCollectionMore(hidden), style: quiet),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(margin, 8, margin, 0),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(_target, _target),
              ),
              onPressed: () => unawaited(
                GoRouter.of(context).push<void>(
                  ModuleRoute(
                    instanceId: source.instance.instance.id,
                    path: collectionsPath,
                  ).location,
                ),
              ),
              icon: const Icon(Icons.collections_bookmark_outlined),
              label: Text(strings.movieCollectionOpen),
            ),
          ),
        ),
      ],
    );
  }
}

class _Look {
  const _Look({
    required this.entry,
    required this.tone,
    required this.icon,
    required this.word,
    required this.spoken,
    required this.title,
    required this.quiet,
    required this.notInLibrary,
    required this.thisMovie,
  });

  factory _Look.of(
    BuildContext context,
    CollectionEntry entry,
    ItemState currentState,
  ) {
    final strings = RadarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = ItemStateColors.ofContext(context);
    final movie = entry.movie;
    final ItemState? state = entry.current
        ? currentState
        : movie.inLibrary
        ? entry.state
        : movie.excluded
        ? null
        : movie.status == MovieStatus.released
        ? ItemState.missing
        : ItemState.unreleased;
    final (tone, icon, word) = switch (state) {
      final state? => (colors.of(state), state.stateIcon, state.stateLabel(ui)),
      null when movie.excluded && !movie.inLibrary => (
        colors.unmonitored,
        ItemState.unmonitored.stateIcon,
        strings.collectionMovieExcluded,
      ),
      null => (
        null,
        Icons.video_library_outlined,
        strings.movieCollectionInLibrary,
      ),
    };
    final year = movie.year;
    return _Look(
      entry: entry,
      tone: tone,
      icon: icon,
      word: word,
      spoken: [
        movie.title,
        ?(year == null ? null : '$year'),
        word,
        if (entry.current) strings.movieCollectionThisMovie,
        if (!movie.inLibrary) strings.movieCollectionNotInLibrary,
      ].join(', '),
      title: theme.textTheme.bodyMedium!,
      quiet: theme.textTheme.bodySmall!.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
      notInLibrary: strings.movieCollectionNotInLibrary,
      thisMovie: strings.movieCollectionThisMovie,
    );
  }

  final CollectionEntry entry;

  final StateTone? tone;

  final IconData icon;

  final String word;

  final String spoken;

  final TextStyle title;

  final TextStyle quiet;

  final String notInLibrary;

  final String thisMovie;

  static double _text(
    BuildContext context,
    String text,
    TextStyle style,
    double width, {
    int? maxLines,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: maxLines,
    )..layout(maxWidth: max(width, 1));
    final height = painter.height;
    painter.dispose();
    return height;
  }

  double height(BuildContext context, double tileWidth) {
    final inner = tileWidth - 2 * _pad;
    final icon = MediaQuery.textScalerOf(context).scale(16);
    final movie = entry.movie;
    final chipText = tone == null
        ? _text(context, word, quiet, inner - icon - 4)
        : _text(context, word, title, inner - 2 * _chipPad - icon - 4) +
              2 * _chipVertical;
    final parts = [
      _posterWidth * 1.5,
      _text(context, movie.title, title, inner, maxLines: 2),
      if (movie.year != null) _text(context, '${movie.year}', quiet, inner),
      chipText,
      if (entry.current) _text(context, thisMovie, title, inner),
      if (!movie.inLibrary) _text(context, notInLibrary, quiet, inner),
    ];
    return parts.fold<double>(0, (sum, part) => sum + part) +
        (parts.length - 1) * _spacing +
        2 * _pad +
        _slack;
  }
}

const _pad = 4.0;

const _spacing = 4.0;

const _chipPad = 6.0;

const _chipVertical = 2.0;

const _slack = 2.0;

class _Tile extends StatelessWidget {
  const _Tile({
    required this.entry,
    required this.look,
    required this.width,
    required this.artwork,
    required this.onOpen,
  });

  final CollectionEntry entry;

  final _Look look;

  final double width;

  final ArtworkLoader artwork;

  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    final theme = Theme.of(context);
    final movie = entry.movie;
    final year = movie.year;
    final tone = look.tone;
    final chip = tone == null
        ? Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                look.icon,
                size: MediaQuery.textScalerOf(context).scale(16),
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Flexible(child: Text(look.word, style: look.quiet)),
            ],
          )
        : StateChip(tone: tone, icon: look.icon, text: look.word);
    final body = Padding(
      padding: const EdgeInsets.all(_pad),
      child: DefaultTextStyle(
        style: look.title,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: _spacing,
          children: [
            SizedBox(
              width: _posterWidth,
              height: _posterWidth * 1.5,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: ArtworkPoster(
                  kind: MediaKind.movie,
                  images: movie.images,
                  artwork: artwork,
                  width: _posterWidth,
                ),
              ),
            ),
            Text(movie.title, maxLines: 2, overflow: TextOverflow.ellipsis),
            if (year != null) Text('$year', style: look.quiet),
            chip,
            if (entry.current) Text(look.thisMovie),
            if (!movie.inLibrary) Text(look.notInLibrary, style: look.quiet),
          ],
        ),
      ),
    );
    final framed = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: entry.current
              ? theme.colorScheme.primary
              : theme.colorScheme.outlineVariant,
          width: entry.current ? 2 : 1,
        ),
      ),
      child: body,
    );
    return SizedBox(
      width: width,
      child: Semantics(
        button: onOpen != null,
        label: look.spoken,
        hint: onOpen == null ? null : strings.collectionMovieOpenHint,
        excludeSemantics: true,
        onTap: onOpen,
        child: onOpen == null
            ? framed
            : InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onOpen,
                child: framed,
              ),
      ),
    );
  }
}
