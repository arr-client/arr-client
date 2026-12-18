library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'chart_cards.dart';
import 'series_missing_card.dart';
import 'stat_links.dart';
import 'statistics_logic.dart';

class CompositionBlock extends StatelessWidget {
  const CompositionBlock({
    required this.stats,
    required this.profiles,
    required this.tags,
    required this.instanceId,
    this.links,
    this.saved,
    super.key,
  });

  final String instanceId;
  final Duration? saved;
  final LibraryStats stats;
  final Map<int, String> profiles;
  final Map<int, String> tags;
  final StatLinks? links;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);

    StatLine line(String label, int count, VoidCallback? open) => StatLine(
      label: label,
      count: count,
      open: open,
      openLabel: open == null ? null : strings.statsOpenSeriesIn(count, label),
    );

    final statuses = [
      (SeriesStatus.continuing, strings.statsStatusContinuing),
      (SeriesStatus.ended, strings.statsStatusEnded),
      (SeriesStatus.upcoming, strings.statsStatusUpcoming),
      (SeriesStatus.deleted, strings.statsStatusDeleted),
      (SeriesStatus.unknown, strings.statsStatusUnknown),
    ];
    final types = [
      (SeriesType.standard, strings.statsTypeStandard),
      (SeriesType.daily, strings.statsTypeDaily),
      (SeriesType.anime, strings.statsTypeAnime),
      (SeriesType.unknown, strings.statsTypeUnknown),
    ];
    final missing = links?.openWanted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        linesCard(
          context,
          title: strings.statsChartStatus,
          countHeading: strings.statsColSeries,
          lines: [
            for (final (key, label) in statuses)
              line(
                label,
                stats.byStatus[key] ?? 0,
                key == SeriesStatus.unknown
                    ? null
                    : links?.facet(facetStatus, key.name),
              ),
          ],
        ),
        linesCard(
          context,
          title: strings.statsChartType,
          countHeading: strings.statsColSeries,
          lines: [
            for (final (key, label) in types)
              line(
                label,
                stats.byType[key] ?? 0,
                key == SeriesType.unknown
                    ? null
                    : links?.facet(facetSeriesType, key.name),
              ),
          ],
        ),
        partsCard(context, strings.statsChartEpisodes, [
          statPart(
            context,
            strings.statsEpisodeDownloaded,
            stats.downloadedEpisodes,
            ItemState.downloaded.stateIcon,
            colors.downloaded,
            stats.totalEpisodes,
          ),
          statPart(
            context,
            strings.statsEpisodeMissing,
            stats.missing,
            ItemState.missing.stateIcon,
            colors.missing,
            stats.totalEpisodes,
            open: missing,
            openLabel: strings.statsOpenWanted(stats.missing),
          ),
          statPart(
            context,
            strings.statsEpisodeNotWanted,
            stats.notWanted,
            Icons.hourglass_empty,
            colors.unreleased,
            stats.totalEpisodes,
          ),
        ], countHeading: strings.statsColCount),
        SeriesMissingCard(
          stats: stats,
          instanceId: instanceId,
          links: links,
          saved: saved,
        ),
        _ranked(
          context,
          strings.statsChartProfiles,
          stats.byProfile,
          (key) => profiles[key] ?? strings.statsUnnamedProfile(key as int),
          (key) => links?.profile(key as int),
        ),
        _ranked(
          context,
          strings.statsChartTags,
          stats.byTag,
          (key) => tags[key] ?? strings.statsUnnamedTag(key as int),
          (key) => links?.tag(key as int),
        ),
        _ranked(
          context,
          strings.statsChartNetworks,
          stats.byNetwork,
          (key) => '$key',
          (key) => links?.facet(facetNetwork, key as String),
        ),
        _ranked(
          context,
          strings.statsChartGenres,
          stats.byGenre,
          (key) => '$key',
          (key) => links?.facet(facetGenre, key as String),
        ),
      ],
    );
  }

  Widget _ranked(
    BuildContext context,
    String title,
    List<StatGroup> groups,
    String Function(Object key) name,
    VoidCallback? Function(Object key) open,
  ) {
    final strings = AppLocalizations.of(context);
    return rankedCard(
      context,
      title: title,
      groups: groups,
      name: name,
      open: open,
      openLabel: strings.statsOpenSeriesIn,
      countHeading: strings.statsColSeries,
    );
  }
}
