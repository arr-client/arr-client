library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../artwork/row_thumbnail.dart';
import '../calendar/service_answer.dart';
import '../home/dashboard/dashboard_logic.dart' show percentOf;
import 'chart_card.dart';
import 'group_chart.dart';
import 'stat_links.dart';
import 'statistics_logic.dart';
import 'totals_block.dart';

const savedLibraryAfter = Duration(days: 1);

Duration? savedLibraryAge(ServiceAnswer<LibraryItem>? answer, DateTime now) {
  final readAt = answer?.fetchedAt;
  if (answer == null || readAt == null) return null;
  final age = now.difference(readAt);
  return answer.failure != null || age >= savedLibraryAfter ? age : null;
}

String savedAgeText(UiLocalizations l10n, Duration age) {
  if (age.inDays > 0) return l10n.staleDays(age.inDays);
  if (age.inHours > 0) return l10n.staleHours(age.inHours);
  if (age.inMinutes > 0) return l10n.staleMinutes(age.inMinutes);
  return l10n.staleUnderAMinute;
}

class SeriesMissingCard extends StatelessWidget {
  const SeriesMissingCard({
    required this.stats,
    required this.instanceId,
    this.links,
    this.saved,
    super.key,
  });

  final LibraryStats stats;
  final String instanceId;
  final StatLinks? links;
  final Duration? saved;

  @override
  Widget build(BuildContext context) {
    final rows = stats.mostMissing;
    if (rows.isEmpty) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    final unmonitored = stats.unmonitoredMissing;
    final others = stats.otherMissingSeries;
    final age = saved;
    return ChartCard(
      title: strings.statsChartMostMissing,
      note: age == null
          ? null
          : strings.statsMostMissingSaved(
              savedAgeText(UiLocalizations.of(context), age),
            ),
      chart: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final row in rows)
            SeriesMissingRow(
              gap: row,
              instanceId: instanceId,
              open: links?.item(row.ref, row.title),
            ),
        ],
      ),
      columns: [
        strings.statsColName,
        strings.statsColMissingEpisodes,
        strings.statsColShare,
      ],
      rows: [
        for (final row in rows)
          [
            row.title,
            countText(context, row.missing),
            percentText(context, percentOf(row.missing, row.wanted)),
          ],
      ],
      footer: [
        if (others > 0) strings.statsMostMissingMoreSeries(others),
        unmonitored > 0
            ? strings.statsMostMissingSeriesFooterUnmonitored(unmonitored)
            : strings.statsMostMissingSeriesFooter,
      ].join(' '),
    );
  }
}

class SeriesMissingRow extends StatelessWidget {
  const SeriesMissingRow({
    required this.gap,
    required this.instanceId,
    this.open,
    super.key,
  });

  final SeriesGap gap;
  final String instanceId;
  final VoidCallback? open;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tone = ItemStateColors.ofContext(context).missing;
    final share = percentOf(gap.missing, gap.wanted);
    final count = strings.statsMissingEpisodesCount(gap.missing);
    final scale = MediaQuery.textScalerOf(context);
    return Semantics(
      container: true,
      button: open != null,
      label: open == null
          ? strings.statsMostMissingSeriesNamed(gap.title, gap.missing)
          : strings.statsMostMissingSeriesOpens(gap.title, gap.missing),
      onTap: open,
      excludeSemantics: true,
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PosterThumbnail(
                  instanceId: instanceId,
                  kind: MediaKind.series,
                  images: gap.images,
                  title: gap.title,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              gap.title,
                              style: theme.textTheme.bodyLarge,
                            ),
                          ),
                          if (open != null)
                            Icon(
                              Icons.chevron_right,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: tone.container,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    ItemState.missing.stateIcon,
                                    size: scale.scale(16),
                                    color: tone.accent,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      count,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(color: tone.onContainer),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Text(
                            strings.statsMissingOfItsEpisodes(
                              percentText(context, share),
                            ),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 10,
                        child: CustomPaint(
                          painter: BarPainter(
                            fraction: gap.wanted == 0
                                ? 0
                                : gap.missing / gap.wanted,
                            fill: tone.accent,
                            track: theme.colorScheme.surfaceContainerHighest,
                          ),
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
    );
  }
}
