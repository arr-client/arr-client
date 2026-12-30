import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/radarr_localizations.dart';
import 'movie_actions.dart';
import 'movie_actions_controller.dart';
import 'movie_collection.dart';
import 'movie_collection_controller.dart';
import 'movie_detail_controller.dart';
import 'movie_detail_header.dart';
import 'movie_detail_sections.dart';
import 'movie_extras.dart';
import 'movie_file_card.dart';
import 'movie_header_parts.dart';
import 'movie_links.dart';
import 'movie_steps.dart';

class MovieDetailScreen extends ConsumerWidget {
  const MovieDetailScreen({required this.source, super.key});

  final MovieDetailSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = RadarrLocalizations.of(context);
    final provider = movieDetailProvider(source);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    Future<void> refresh() {
      DetailSlotScope.refresh(context, source.item);
      ref.invalidate(extraFilesProvider(source));
      if (ref.read(provider).movie case ViewData(:final value)) {
        if (movieCollectionKeyOf(source, value) case final key?) {
          unawaited(ref.read(movieCollectionProvider(key).notifier).refresh());
        }
      }
      return ref.read(provider.notifier).refresh();
    }

    ref.listen(movieActionsProvider(source), (_, _) {});

    return RouteCurrentListener(
      onChanged: (current) =>
          ref.read(movieActionsProvider(source).notifier).shown = current,
      child: Scaffold(
        appBar: AppBar(
          title: Text(switch (state.movie) {
            ViewData(staleness: Staleness(failure: NotFound())) => '',
            ViewData(:final value) => value.title,
            ViewLoading() || ViewError() => '',
          }),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: strings.movieRefresh,
              onPressed: () => unawaited(refresh()),
            ),
            if (state.movie case ViewData(:final value, :final staleness)
                when staleness?.failure is! NotFound)
              ShareTitleButton(ShareTitle.ofMovie(value)),
            if (state.movie case ViewData(:final value, :final staleness)
                when staleness?.failure is! NotFound)
              MovieMenu(
                source: source,
                movie: value,
                isStale: staleness != null,
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: RefreshIndicator(
            onRefresh: refresh,
            child: StateScaffold<Movie>(
              state: state.movie,
              itemId: source.item,
              skeleton: (_) => const TitleSkeleton(),
              onRetry: () => unawaited(refresh()),
              builder: (context, movie, {required isStale}) => _Content(
                movie,
                state,
                source: source,
                controller: controller,
                isStale: isStale,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Content extends ConsumerStatefulWidget {
  const _Content(
    this.movie,
    this.state, {
    required this.source,
    required this.controller,
    required this.isStale,
  });

  final Movie movie;
  final MovieDetailState state;
  final MovieDetailSource source;
  final MovieDetailController controller;
  final bool isStale;

  @override
  ConsumerState<_Content> createState() => _ContentState();
}

class _ContentState extends ConsumerState<_Content> {
  var _allCast = false;

  var _allCrew = false;

  @override
  Widget build(BuildContext context) {
    final movie = widget.movie;
    final state = widget.state;
    final source = widget.source;
    final controller = widget.controller;
    final isStale = widget.isStale;
    final strings = RadarrLocalizations.of(context);
    final offline = switch (state.movie) {
      ViewData(:final staleness?) => staleness.failure != null,
      _ => false,
    };
    final deleting = ref.watch(
      movieActionsProvider(source).select((state) => state.fileBusy),
    );
    final screen = context;
    final listed = switch (state.files) {
      ViewData(:final value, staleness: null) => value,
      _ => null,
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
        Widget inset(Widget child) => Padding(
          padding: EdgeInsets.symmetric(horizontal: margin),
          child: child,
        );
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            MovieHeader(
              source: source,
              movie: movie,
              isStale: isStale,
              inset: margin,
            ),
            inset(MovieSourceLines(source: source, movie: movie)),
            const SizedBox(height: 20),
            inset(
              MovieActions(
                source: source,
                movie: movie,
                isStale: isStale,
                searchInHeader: MovieHeader.offersSearch(source, movie),
              ),
            ),
            if (movie.overview case final overview?) ...[
              inset(MovieSectionHeading(strings.movieSynopsis)),
              inset(MovieOverview(overview)),
            ],
            DetailSlot(
              DetailSlotName.watchProviders,
              item: movie.ref,
              tmdbId: movie.ids.tmdb,
            ),
            DetailSlot(
              DetailSlotName.trailer,
              item: movie.ref,
              tmdbId: movie.ids.tmdb,
              title: movie.title,
            ),
            ...movieCreditChildren(
              context,
              state: state.credits,
              offline: offline,
              onRetry: () => unawaited(controller.retryCredits()),
              artwork: source.instance.artwork,
              allCast: _allCast,
              allCrew: _allCrew,
              onShowAllCast: () => setState(() => _allCast = true),
              onShowAllCrew: () => setState(() => _allCrew = true),
              inset: inset,
            ),
            DetailSlot(
              DetailSlotName.moreLikeThis,
              item: movie.ref,
              tmdbId: movie.ids.tmdb,
            ),
            MovieCollectionSection(source: source, movie: movie),
            if (movie.awaitsSearch)
              inset(
                LastSearchedLine(
                  searched: movie.lastSearchTime,
                  reported: source.reportsLastSearch,
                  staleness: switch (state.movie) {
                    ViewData(:final staleness) => staleness,
                    _ => null,
                  },
                ),
              ),
            inset(MovieSteps(source: source)),
            inset(DetailSlot(DetailSlotName.downloadProgress, item: movie.ref)),
            inset(
              DetailSlot(
                DetailSlotName.requestedInSeerr,
                item: movie.ref,
                tmdbId: movie.ids.tmdb,
              ),
            ),
            inset(MovieSectionHeading(strings.movieFileHeading)),
            inset(
              MovieFiles(
                missing: movie.state == ItemState.missing,
                files: listed ?? [?movie.file],
                onDelete: listed == null || isStale || deleting
                    ? null
                    : (file) => unawaited(
                        deleteMovieFile(screen, ref, source, movie, file),
                      ),
                onEdit: listed == null || isStale || deleting
                    ? null
                    : (file) => unawaited(
                        editMovieFile(screen, ref, source, movie, file),
                      ),
                onHistory: () =>
                    unawaited(source.instance.navigator.openHistory(movie.ref)),
              ),
            ),
            inset(DetailSlot(DetailSlotName.subtitles, item: movie.ref)),
            inset(MovieExtras(source: source, offline: offline)),
            inset(MovieSectionHeading(strings.movieDetails)),
            inset(
              MovieFacts(
                movie: movie,
                options: state.options,
                onRetry: () => unawaited(controller.retryOptions()),
              ),
            ),
            inset(
              MovieHistory(
                state: state.history,
                onRetry: () => unawaited(controller.retryHistory()),
                onShowAll: () =>
                    unawaited(source.instance.navigator.openHistory(movie.ref)),
              ),
            ),
            inset(MovieLinks(movieLinks(movie.ids))),
            inset(MovieAlternateTitlesButton(movie.alternateTitles)),
          ],
        );
      },
    );
  }
}
