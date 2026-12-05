library;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/today.dart';
import 'chart_card.dart';
import 'chart_parts.dart';
import 'statistics_logic.dart';
import 'totals_block.dart';

class ActivityBlock extends StatelessWidget {
  const ActivityBlock({
    required this.stats,
    required this.showAired,
    required this.showSize,
    required this.onRange,
    super.key,
  });

  final ActivityStats stats;
  final bool showAired;
  final bool showSize;
  final ValueChanged<ActivityRange> onRange;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final scheme = Theme.of(context).colorScheme;
    final material = MaterialLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final days = stats.range.days;

    String barLabel(ActivityBucket bucket) {
      if (stats.range.weekly) return DateFormat.Md(locale).format(bucket.start);
      if (stats.range == ActivityRange.week) {
        return material.narrowWeekdays[bucket.start.weekday % 7];
      }
      return '${bucket.start.day}';
    }

    String period(ActivityBucket bucket) {
      if (!stats.range.weekly) return material.formatMediumDate(bucket.start);
      return strings.statsSpan(
        material.formatShortDate(bucket.start),
        material.formatShortDate(addDays(bucket.start, bucket.days - 1)),
      );
    }

    final sizeSummary = stats.imports == 0
        ? strings.statsSizeSummary(0, days, '')
        : stats.sized
        ? strings.statsSizeSummary(
            stats.imports,
            days,
            formatBytes(context, stats.bytes),
          )
        : strings.statsSizeUnknown(stats.imports, days);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            label: strings.statsRangeLabel,
            child: Wrap(
              spacing: 8,
              children: [
                for (final range in ActivityRange.values)
                  ChoiceChip(
                    label: Text(strings.statsRangeDays(range.days)),
                    selected: stats.range == range,
                    onSelected: (_) => onRange(range),
                  ),
              ],
            ),
          ),
        ),
        if (showAired)
          ChartCard(
            title: strings.statsChartAired,
            summary: strings.statsAiredSummary(
              stats.aired,
              stats.downloaded,
              days,
              percentText(context, stats.percentDownloaded),
            ),
            chart: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TimeBars(
                  outlined: true,
                  fill: colors.downloaded.accent,
                  columns: [
                    for (final bucket in stats.buckets)
                      BarColumn(
                        label: barLabel(bucket),
                        outer: stats.busiestAired == 0
                            ? 0
                            : bucket.aired / stats.busiestAired,
                        inner: bucket.aired == 0
                            ? 0
                            : bucket.downloaded / bucket.aired,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                _Legend(
                  entries: [
                    (
                      strings.dashboardLegendAired,
                      BoxDecoration(
                        border: Border.all(
                          color: scheme.onSurfaceVariant,
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    (
                      strings.dashboardLegendDownloaded,
                      BoxDecoration(
                        color: colors.downloaded.accent,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            columns: [
              strings.statsColPeriod,
              strings.statsColAired,
              strings.statsColDownloaded,
              strings.statsColMissing,
            ],
            rows: [
              for (final bucket in stats.buckets.reversed)
                [
                  period(bucket),
                  countText(context, bucket.aired),
                  countText(context, bucket.downloaded),
                  countText(context, bucket.missing),
                ],
            ],
          ),
        if (showSize)
          ChartCard(
            title: strings.statsChartSize,
            summary: sizeSummary,
            chart: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TimeBars(
                  outlined: false,
                  fill: colors.downloading.accent,
                  columns: [
                    for (final bucket in stats.buckets)
                      BarColumn(
                        label: barLabel(bucket),
                        outer: stats.sized
                            ? (stats.biggestBytes == 0
                                  ? 0
                                  : bucket.bytes / stats.biggestBytes)
                            : (stats.biggestImports == 0
                                  ? 0
                                  : bucket.imports / stats.biggestImports),
                        inner: 0,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                _Legend(
                  entries: [
                    (
                      stats.sized
                          ? strings.statsLegendSize
                          : strings.statsColImported,
                      BoxDecoration(
                        color: colors.downloading.accent,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            columns: [
              strings.statsColPeriod,
              strings.statsColImported,
              if (stats.sized) strings.statsColSize,
            ],
            rows: [
              for (final bucket in stats.buckets.reversed)
                [
                  period(bucket),
                  countText(context, bucket.imports),
                  if (stats.sized) formatBytes(context, bucket.bytes),
                ],
            ],
          ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.entries});

  final List<(String, BoxDecoration)> entries;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    runSpacing: 4,
    children: [
      for (final (text, decoration) in entries)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: DecoratedBox(decoration: decoration),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(text, style: Theme.of(context).textTheme.bodySmall),
            ),
          ],
        ),
    ],
  );
}
