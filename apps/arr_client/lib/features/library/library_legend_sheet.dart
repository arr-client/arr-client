library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/calendar_look.dart';
import 'library_controller.dart';
import 'library_entry.dart';
import 'library_state.dart';
import 'state_appearance.dart';

Future<void> showLibraryLegend(BuildContext context, MediaKind kind) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => LibraryLegendSheet(kind: kind),
    );

final class LibrarySummary {
  const LibrarySummary({
    this.series = 0,
    this.ended = 0,
    this.continuing = 0,
    this.monitored = 0,
    this.unmonitored = 0,
    this.episodes = 0,
    this.files = 0,
    this.bytes = 0,
  });

  factory LibrarySummary.of(Iterable<Series> series) {
    var count = 0;
    var ended = 0;
    var continuing = 0;
    var monitored = 0;
    var episodes = 0;
    var files = 0;
    var bytes = 0;
    for (final item in series) {
      count += 1;
      if (item.status == SeriesStatus.ended) ended += 1;
      if (item.status == SeriesStatus.continuing) continuing += 1;
      if (item.monitored) monitored += 1;
      episodes += item.totalEpisodeCount;
      files += item.episodeFileCount;
      bytes += item.sizeOnDisk;
    }
    return LibrarySummary(
      series: count,
      ended: ended,
      continuing: continuing,
      monitored: monitored,
      unmonitored: count - monitored,
      episodes: episodes,
      files: files,
      bytes: bytes,
    );
  }

  final int series;
  final int ended;
  final int continuing;
  final int monitored;
  final int unmonitored;
  final int episodes;
  final int files;
  final int bytes;
}

LibrarySummary summaryOf(LibraryState state) => LibrarySummary.of([
  for (final source in state.shown)
    for (final entry in source.entries ?? const <LibraryEntry>[])
      if (entry.item case final Series series) series,
]);

final class MovieSummary {
  const MovieSummary({
    this.movies = 0,
    this.monitored = 0,
    this.unmonitored = 0,
    this.missing = 0,
    this.downloading = 0,
    this.belowCutoff = 0,
    this.bytes = 0,
  });

  factory MovieSummary.of(Iterable<Movie> movies) {
    var count = 0;
    var monitored = 0;
    var missing = 0;
    var downloading = 0;
    var belowCutoff = 0;
    var bytes = 0;
    for (final movie in movies) {
      count += 1;
      if (movie.monitored) monitored += 1;
      if (movie.belowCutoff) belowCutoff += 1;
      if (movie.state == ItemState.missing) missing += 1;
      if (movie.state == ItemState.downloading) downloading += 1;
      bytes += movie.sizeOnDisk;
    }
    return MovieSummary(
      movies: count,
      monitored: monitored,
      unmonitored: count - monitored,
      missing: missing,
      downloading: downloading,
      belowCutoff: belowCutoff,
      bytes: bytes,
    );
  }

  final int movies;
  final int monitored;
  final int unmonitored;
  final int missing;
  final int downloading;
  final int belowCutoff;
  final int bytes;
}

MovieSummary movieSummaryOf(LibraryState state) => MovieSummary.of([
  for (final source in state.shown)
    for (final entry in source.entries ?? const <LibraryEntry>[])
      if (entry.item case final Movie movie) movie,
]);

extension _MovieStateHint on ItemState {
  String movieHint(AppLocalizations strings) => switch (this) {
    ItemState.downloading => strings.libraryLegendMovieDownloading,
    ItemState.needsAttention => strings.libraryLegendMovieNeedsAttention,
    ItemState.downloaded => strings.libraryLegendMovieDownloaded,
    ItemState.partial => strings.libraryLegendMovieDownloaded,
    ItemState.unmonitored => strings.libraryLegendMovieUnmonitored,
    ItemState.unreleased => strings.libraryLegendMovieUnreleased,
    ItemState.missing => strings.libraryLegendMovieMissing,
  };
}

const _movieLegendOrder = [
  ItemState.missing,
  ItemState.downloading,
  ItemState.downloaded,
  ItemState.needsAttention,
  ItemState.unmonitored,
  ItemState.unreleased,
];

const _legendOrder = [
  ItemState.missing,
  ItemState.downloading,
  ItemState.downloaded,
  ItemState.partial,
  ItemState.needsAttention,
  ItemState.unmonitored,
  ItemState.unreleased,
];

class LibraryLegendSheet extends ConsumerWidget {
  const LibraryLegendSheet({required this.kind, super.key});

  final MediaKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final library = ref.watch(libraryProvider(kind));
    final movies = kind == MediaKind.movie;
    final summary = summaryOf(library);
    final movieSummary = movieSummaryOf(library);
    final number = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    ).format;
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        margin,
        0,
        margin,
        16 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Heading(strings.libraryLegend, large: true),
          _Heading(
            movies
                ? strings.libraryLegendMovieStates
                : strings.libraryLegendStates,
          ),
          for (final state in movies ? _movieLegendOrder : _legendOrder)
            _KeyRow(
              chip: StateChip(
                tone: state.tone(context),
                icon: state.icon,
                text: state.label(strings),
              ),
              word: state.label(strings),
              hint: movies
                  ? state.movieHint(strings)
                  : state.stateHint(UiLocalizations.of(context)),
            ),
          if (movies)
            _KeyRow(
              chip: const BelowCutoffChip(),
              word: UiLocalizations.of(context).belowCutoff,
              hint: strings.libraryLegendMovieBelowCutoff,
            ),
          if (!movies) ...[
            _KeyRow(
              chip: StatusChip(CalendarStatus.onAir),
              word: CalendarStatus.onAir.label(strings),
              hint: strings.libraryLegendOnAir,
            ),
            _KeyRow(
              chip: const NewMarker(),
              word: UiLocalizations.of(context).newBadge,
              hint: strings.libraryLegendNew,
            ),
          ],
          _Heading(strings.libraryLegendProgress),
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                movies
                    ? strings.libraryLegendMovieProgressHint
                    : strings.libraryLegendProgressHint,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ),
          _Heading(strings.libraryAbout),
          if (movies)
            if (movieSummary.movies == 0)
              Text(
                strings.libraryAboutEmptyMovies,
                style: theme.textTheme.bodyMedium,
              )
            else ...[
              _Fact(strings.libraryAboutMovies, number(movieSummary.movies)),
              _Fact(
                strings.libraryAboutMonitored,
                number(movieSummary.monitored),
              ),
              _Fact(
                strings.libraryAboutUnmonitored,
                number(movieSummary.unmonitored),
              ),
              _Fact(strings.libraryAboutMissing, number(movieSummary.missing)),
              _Fact(
                strings.libraryAboutDownloading,
                number(movieSummary.downloading),
              ),
              _Fact(
                UiLocalizations.of(context).belowCutoff,
                number(movieSummary.belowCutoff),
              ),
              _Fact(
                strings.libraryAboutSize,
                formatBytes(context, movieSummary.bytes),
              ),
            ]
          else if (summary.series == 0)
            Text(strings.libraryAboutEmpty, style: theme.textTheme.bodyMedium)
          else ...[
            _Fact(strings.libraryAboutSeries, number(summary.series)),
            _Fact(strings.libraryAboutEnded, number(summary.ended)),
            _Fact(strings.libraryAboutContinuing, number(summary.continuing)),
            _Fact(strings.libraryAboutMonitored, number(summary.monitored)),
            _Fact(strings.libraryAboutUnmonitored, number(summary.unmonitored)),
            _Fact(strings.libraryAboutEpisodes, number(summary.episodes)),
            _Fact(strings.libraryAboutFiles, number(summary.files)),
            _Fact(
              strings.libraryAboutSize,
              formatBytes(context, summary.bytes),
            ),
          ],
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(strings.libraryLegendClose),
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.large = false});

  final String text;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(top: large ? 0 : 16, bottom: 8),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: large
              ? theme.textTheme.titleLarge
              : theme.textTheme.titleSmall,
        ),
      ),
    );
  }
}

class _KeyRow extends StatelessWidget {
  const _KeyRow({required this.chip, required this.word, required this.hint});

  final Widget chip;
  final String word;
  final String hint;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: '$word. $hint',
    child: ExcludeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              chip,
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(hint, style: Theme.of(context).textTheme.bodySmall),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      label: '$label: $value',
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
              const SizedBox(width: 16),
              Text(value, style: theme.textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }
}
