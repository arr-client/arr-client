library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../home/dashboard/dashboard_logic.dart' show percentOf;
import 'chart_card.dart';
import 'chart_parts.dart';
import 'statistics_logic.dart';
import 'totals_block.dart';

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
        Part(
          label: label,
          count: count,
          icon: icon,
          tone: tone,
          share: percentText(context, of == 0 ? 0 : percentOf(count, of)),
        );

    Widget composition(String title, List<Part> parts) {
      final shown = [
        for (final p in parts)
          if (p.count > 0) p,
      ];
      return ChartCard(
        title: title,
        summary: strings.statsCompositionSummary(
          title,
          [for (final p in shown) strings.statsPart(p.label, p.count)]
              .join(', '),
        ),
        chart: CompositionChart(parts: shown),
        columns: [
          strings.statsColName,
          strings.statsColCount,
          strings.statsColShare,
        ],
        rows: [
          for (final p in shown)
            [p.label, countText(context, p.count), p.share],
        ],
      );
    }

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
    if (groups.isEmpty) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final cycle = [
      colors.downloading,
      colors.unreleased,
      colors.partial,
      colors.needsAttention,
      colors.onAir,
      colors.downloaded,
    ];
    final cut = groups.any((group) => group.key == otherGroup);
    final biggest = groups.fold(
      0,
      (most, g) => g.count > most ? g.count : most,
    );
    final lines = [
      for (final group in groups)
        (
          label: group.key == otherGroup ? strings.statsOther : name(group.key),
          value: strings.statsGroupValue(
            group.count,
            formatBytes(context, group.size),
          ),
          group: group,
        ),
    ];
    return ChartCard(
      title: title,
      summary: strings.statsCompositionSummary(
        cut ? strings.statsTopAndOther(title, topGroupLimit) : title,
        [
          for (final line in lines)
            strings.statsGroupSentence(line.label, line.value),
        ].join('; '),
      ),
      chart: RankedChart(
        rows: [
          for (final (index, line) in lines.indexed)
            RankedRow(
              label: line.label,
              value: line.value,
              fraction: biggest == 0 ? 0 : line.group.count / biggest,
              tone: lines[index].group.key == otherGroup
                  ? colors.unmonitored
                  : cycle[index % cycle.length],
            ),
        ],
      ),
      columns: [
        cut ? strings.statsColNameTop(topGroupLimit) : strings.statsColName,
        strings.statsColSeries,
        strings.statsColSize,
      ],
      rows: [
        for (final line in lines)
          [
            line.label,
            countText(context, line.group.count),
            formatBytes(context, line.group.size),
          ],
      ],
    );
  }
}
