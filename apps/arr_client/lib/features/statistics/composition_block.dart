library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'chart_cards.dart';
import 'chart_parts.dart';
import 'statistics_logic.dart';

class CompositionBlock extends StatelessWidget {
  const CompositionBlock({
    required this.stats,
    required this.profiles,
    required this.tags,
    super.key,
  });

  final LibraryStats stats;
  final Map<int, String> profiles;
  final Map<int, String> tags;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final total = stats.seriesCount;

    Part part(String label, int count, IconData icon, StateTone tone, int of) =>
        statPart(context, label, count, icon, tone, of);

    Widget composition(String title, List<Part> parts) =>
        partsCard(context, title, parts);

    final statuses = [
      (
        SeriesStatus.continuing,
        strings.statsStatusContinuing,
        Icons.play_circle_outline,
        colors.onAir,
      ),
      (
        SeriesStatus.ended,
        strings.statsStatusEnded,
        Icons.stop_circle_outlined,
        colors.unmonitored,
      ),
      (
        SeriesStatus.upcoming,
        strings.statsStatusUpcoming,
        Icons.schedule,
        colors.unreleased,
      ),
      (
        SeriesStatus.deleted,
        strings.statsStatusDeleted,
        Icons.delete_outline,
        colors.missing,
      ),
      (
        SeriesStatus.unknown,
        strings.statsStatusUnknown,
        Icons.help_outline,
        colors.partial,
      ),
    ];
    final types = [
      (
        SeriesType.standard,
        strings.statsTypeStandard,
        Icons.tv,
        colors.unreleased,
      ),
      (SeriesType.daily, strings.statsTypeDaily, Icons.today, colors.partial),
      (
        SeriesType.anime,
        strings.statsTypeAnime,
        Icons.animation,
        colors.downloading,
      ),
      (
        SeriesType.unknown,
        strings.statsTypeUnknown,
        Icons.help_outline,
        colors.unmonitored,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        composition(strings.statsChartStatus, [
          for (final (key, label, icon, tone) in statuses)
            part(label, stats.byStatus[key] ?? 0, icon, tone, total),
        ]),
        composition(strings.statsChartType, [
          for (final (key, label, icon, tone) in types)
            part(label, stats.byType[key] ?? 0, icon, tone, total),
        ]),
        composition(strings.statsChartEpisodes, [
          part(
            strings.statsEpisodeDownloaded,
            stats.downloadedEpisodes,
            ItemState.downloaded.stateIcon,
            colors.downloaded,
            stats.totalEpisodes,
          ),
          part(
            strings.statsEpisodeMissing,
            stats.missing,
            ItemState.missing.stateIcon,
            colors.missing,
            stats.totalEpisodes,
          ),
          part(
            strings.statsEpisodeNotWanted,
            stats.notWanted,
            Icons.hourglass_empty,
            colors.unreleased,
            stats.totalEpisodes,
          ),
        ]),
        _ranked(
          context,
          strings.statsChartProfiles,
          stats.byProfile,
          (key) => profiles[key] ?? strings.statsUnnamedProfile(key as int),
        ),
        _ranked(
          context,
          strings.statsChartTags,
          stats.byTag,
          (key) => tags[key] ?? strings.statsUnnamedTag(key as int),
        ),
        _ranked(
          context,
          strings.statsChartNetworks,
          stats.byNetwork,
          (key) => '$key',
        ),
        _ranked(
          context,
          strings.statsChartGenres,
          stats.byGenre,
          (key) => '$key',
        ),
      ],
    );
  }

  Widget _ranked(
    BuildContext context,
    String title,
    List<StatGroup> groups,
    String Function(Object key) name,
  ) {
    final strings = AppLocalizations.of(context);
    return rankedCard(
      context,
      title: title,
      groups: groups,
      name: name,
      value: strings.statsGroupValue,
      countHeading: strings.statsColSeries,
    );
  }
}
