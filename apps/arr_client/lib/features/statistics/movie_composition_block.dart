library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'chart_cards.dart';
import 'chart_parts.dart';
import 'movie_statistics_logic.dart';
import 'stat_links.dart';
import 'statistics_logic.dart';

class MovieCompositionBlock extends StatelessWidget {
  const MovieCompositionBlock({
    required this.stats,
    required this.profiles,
    required this.tags,
    this.links,
    super.key,
  });

  final MovieStats stats;
  final Map<int, String> profiles;
  final Map<int, String> tags;
  final StatLinks? links;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final total = stats.movieCount;

    Part state(
      String label,
      int count,
      ItemState item,
      StateTone tone, {
      Set<ItemState>? among,
    }) => statPart(
      context,
      label,
      count,
      item.stateIcon,
      tone,
      total,
      open: links?.state(among ?? {item}),
      openLabel: strings.statsOpenMoviesIn(count, label),
    );

    final statuses = [
      (MovieStatus.announced, strings.statsMovieStatusAnnounced),
      (MovieStatus.tba, strings.statsMovieStatusTba),
      (MovieStatus.inCinemas, strings.statsMovieStatusInCinemas),
      (MovieStatus.released, strings.statsMovieStatusReleased),
      (MovieStatus.deleted, strings.statsMovieStatusDeleted),
      (MovieStatus.unknown, strings.statsMovieStatusUnknown),
    ];

    Widget ranked(
      String title,
      List<StatGroup> groups,
      String Function(Object key) name, {
      VoidCallback? Function(Object key)? open,
      bool files = false,
      bool bars = false,
    }) => rankedCard(
      context,
      title: title,
      groups: groups,
      name: name,
      open: open,
      bars: bars,
      openLabel: strings.statsOpenMoviesIn,
      countHeading: files ? strings.statsColFiles : strings.statsColMovies,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        partsCard(context, strings.statsChartMovieStates, [
          state(
            strings.statsMovieOnDisk,
            stats.onDisk,
            ItemState.downloaded,
            colors.downloaded,
            among: {ItemState.downloaded, ItemState.partial},
          ),
          state(
            strings.statsMovieMissing,
            stats.missing,
            ItemState.missing,
            colors.missing,
          ),
          state(
            strings.statsMovieDownloading,
            stats.downloading,
            ItemState.downloading,
            colors.downloading,
          ),
          state(
            strings.statsMovieNeedsAttention,
            stats.needsAttention,
            ItemState.needsAttention,
            colors.needsAttention,
          ),
          state(
            strings.statsMovieNotReleased,
            stats.notReleased,
            ItemState.unreleased,
            colors.unreleased,
          ),
          state(
            strings.statsMovieUnmonitored,
            stats.unmonitored,
            ItemState.unmonitored,
            colors.unmonitored,
          ),
        ], countHeading: strings.statsColMovies),
        linesCard(
          context,
          title: strings.statsChartMovieStatus,
          countHeading: strings.statsColMovies,
          lines: [
            for (final (key, label) in statuses)
              StatLine(
                label: label,
                count: stats.byStatus[key] ?? 0,
                open: key == MovieStatus.unknown
                    ? null
                    : links?.facet(facetMovieStatus, key.name),
                openLabel: strings.statsOpenMoviesIn(
                  stats.byStatus[key] ?? 0,
                  label,
                ),
              ),
          ],
        ),
        ranked(
          strings.statsChartProfiles,
          stats.byProfile,
          (key) => profiles[key] ?? strings.statsUnnamedProfile(key as int),
          open: (key) => links?.profile(key as int),
        ),
        ranked(
          strings.statsChartQualities,
          stats.byQuality,
          (key) => '$key',
          files: true,
          bars: true,
        ),
        ranked(
          strings.statsChartDecades,
          stats.byDecade,
          (key) => strings.statsDecade(key as int),
          bars: true,
        ),
        ranked(
          strings.statsChartGenres,
          stats.byGenre,
          (key) => '$key',
          open: (key) => links?.facet(facetGenre, key as String),
        ),
        ranked(
          strings.statsChartStudios,
          stats.byStudio,
          (key) => '$key',
          open: (key) => links?.facet(facetStudio, key as String),
        ),
        ranked(
          strings.statsChartTags,
          stats.byTag,
          (key) => tags[key] ?? strings.statsUnnamedTag(key as int),
          open: (key) => links?.tag(key as int),
        ),
      ],
    );
  }
}
