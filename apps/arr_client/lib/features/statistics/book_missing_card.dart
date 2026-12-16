library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'book_statistics_logic.dart';
import 'chart_card.dart';
import 'group_chart.dart';
import 'stat_links.dart';
import 'totals_block.dart';

class MostMissingCard extends StatelessWidget {
  const MostMissingCard({required this.stats, this.links, super.key});

  final BookStats stats;
  final StatLinks? links;

  @override
  Widget build(BuildContext context) {
    final rows = stats.mostMissing;
    if (rows.isEmpty) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    return ChartCard(
      title: strings.statsChartMostMissing,
      chart: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final row in rows)
            MissingRow(gap: row, open: links?.item(row.ref, row.title)),
        ],
      ),
      columns: [
        strings.statsColName,
        strings.statsColMissing,
        strings.statsColMonitoredBooks,
      ],
      rows: [
        for (final row in rows)
          [
            row.title,
            countText(context, row.missing),
            countText(context, row.books),
          ],
      ],
    );
  }
}

class MissingRow extends StatelessWidget {
  const MissingRow({required this.gap, this.open, super.key});

  final AuthorGap gap;
  final VoidCallback? open;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tone = ItemStateColors.ofContext(context).missing;
    final value = strings.statsAuthorMissing(gap.missing);
    final scale = MediaQuery.textScalerOf(context);
    return Semantics(
      container: true,
      button: open != null,
      label: open == null
          ? strings.statsGroupSentence(gap.title, value)
          : strings.statsOpenAuthorMissing(gap.title),
      value: open == null ? null : value,
      onTap: open,
      excludeSemantics: true,
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(gap.title, style: theme.textTheme.bodyLarge),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Flexible(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: tone.container,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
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
                                  value,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: tone.onContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (open != null)
                      Icon(
                        Icons.chevron_right,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 10,
                  child: CustomPaint(
                    painter: BarPainter(
                      fraction: gap.books == 0 ? 0 : gap.missing / gap.books,
                      fill: tone.accent,
                      track: theme.colorScheme.surfaceContainerHighest,
                    ),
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
