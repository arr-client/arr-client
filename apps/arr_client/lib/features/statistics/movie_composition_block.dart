library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'chart_cards.dart';
import 'chart_parts.dart';
import 'movie_statistics_logic.dart';
import 'statistics_logic.dart';

class MovieCompositionBlock extends StatelessWidget {
  const MovieCompositionBlock({
    required this.stats,
    required this.profiles,
    required this.tags,
    super.key,
  });

  final MovieStats stats;
  final Map<int, String> profiles;
  final Map<int, String> tags;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final total = stats.movieCount;

    Part part(String label, int count, IconData icon, StateTone tone, int of) =>
        statPart(context, label, count, icon, tone, of);

    final statuses = [
      (
        MovieStatus.announced,
        strings.statsMovieStatusAnnounced,
        Icons.campaign_outlined,
        colors.unreleased,
      ),
      (
        MovieStatus.tba,
        strings.statsMovieStatusTba,
        Icons.schedule,
        colors.partial,
      ),
      (
        MovieStatus.inCinemas,
        strings.statsMovieStatusInCinemas,
        Icons.theaters_outlined,
        colors.onAir,
      ),
      (
        MovieStatus.released,
        strings.statsMovieStatusReleased,
        Icons.check_circle_outline,
        colors.downloaded,
      ),
      (
        MovieStatus.deleted,
        strings.statsMovieStatusDeleted,
        Icons.delete_outline,
        colors.missing,
      ),
      (
        MovieStatus.unknown,
        strings.statsMovieStatusUnknown,
        Icons.help_outline,
        colors.unmonitored,
      ),
    ];

    Widget ranked(
      String title,
      List<StatGroup> groups,
      String Function(Object key) name, {
      bool files = false,
    }) => rankedCard(
      context,
      title: title,
      groups: groups,
      name: name,
      value: files
          ? strings.statsGroupValueFiles
          : strings.statsGroupValueMovies,
      countHeading: files ? strings.statsColFiles : strings.statsColMovies,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        partsCard(context, strings.statsChartMovieStates, [
          part(
            strings.statsMovieOnDisk,
            stats.onDisk,
            ItemState.downloaded.stateIcon,
            colors.downloaded,
            total,
          ),
          part(
            strings.statsMovieMissing,
            stats.missing,
            ItemState.missing.stateIcon,
            colors.missing,
            total,
          ),
          part(
            strings.statsMovieDownloading,
            stats.downloading,
            ItemState.downloading.stateIcon,
            colors.downloading,
            total,
          ),
          part(
            strings.statsMovieNeedsAttention,
            stats.needsAttention,
            ItemState.needsAttention.stateIcon,
            colors.needsAttention,
            total,
          ),
          part(
            strings.statsMovieNotReleased,
            stats.notReleased,
            ItemState.unreleased.stateIcon,
            colors.unreleased,
            total,
          ),
          part(
            strings.statsMovieUnmonitored,
            stats.unmonitored,
            ItemState.unmonitored.stateIcon,
            colors.unmonitored,
            total,
          ),
        ]),
        partsCard(context, strings.statsChartMovieStatus, [
          for (final (key, label, icon, tone) in statuses)
            part(label, stats.byStatus[key] ?? 0, icon, tone, total),
        ]),
        ranked(
          strings.statsChartProfiles,
          stats.byProfile,
          (key) => profiles[key] ?? strings.statsUnnamedProfile(key as int),
        ),
        ranked(
          strings.statsChartQualities,
          stats.byQuality,
          (key) => '$key',
          files: true,
        ),
        ranked(
          strings.statsChartDecades,
          stats.byDecade,
          (key) => strings.statsDecade(key as int),
        ),
        ranked(strings.statsChartGenres, stats.byGenre, (key) => '$key'),
        ranked(strings.statsChartStudios, stats.byStudio, (key) => '$key'),
        ranked(
          strings.statsChartTags,
          stats.byTag,
          (key) => tags[key] ?? strings.statsUnnamedTag(key as int),
        ),
      ],
    );
  }
}
