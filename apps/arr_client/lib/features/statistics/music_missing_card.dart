library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../home/dashboard/dashboard_logic.dart' show percentOf;
import 'chart_card.dart';
import 'group_chart.dart';
import 'music_statistics_logic.dart';
import 'totals_block.dart';

class MostMissingCard extends StatelessWidget {
  const MostMissingCard({required this.stats, this.open, super.key});

  final MusicStats stats;
  final ValueChanged<ArtistGap>? open;

  @override
  Widget build(BuildContext context) {
    final rows = stats.mostMissing;
    if (rows.isEmpty) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    final unmonitored = stats.unmonitoredMissing;
    return ChartCard(
      title: strings.statsChartMostMissing,
      chart: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final row in rows)
            MissingRow(gap: row, open: open == null ? null : () => open!(row)),
        ],
      ),
      columns: [
        strings.statsColName,
        strings.statsColMissingTracks,
        strings.statsColShare,
      ],
      rows: [
        for (final row in rows)
          [
            row.title,
            countText(context, row.missing),
            percentText(context, percentOf(row.missing, row.tracks)),
          ],
      ],
      footer: unmonitored > 0
          ? strings.statsMostMissingFooterUnmonitored(unmonitored)
          : strings.statsMostMissingFooter,
    );
  }
}

class MissingRow extends StatelessWidget {
  const MissingRow({required this.gap, this.open, super.key});

  final ArtistGap gap;
  final VoidCallback? open;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tone = ItemStateColors.ofContext(context).missing;
    final share = percentOf(gap.missing, gap.tracks);
    final count = strings.statsMissingTracksCount(gap.missing);
    return Semantics(
      container: true,
      button: open != null,
      label: open == null
          ? strings.statsMostMissingNamed(gap.title, gap.missing)
          : strings.statsMostMissingOpens(gap.title, gap.missing),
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
                Row(
                  children: [
                    Expanded(
                      child: Text(gap.title, style: theme.textTheme.bodyLarge),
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
                              size: 16,
                              color: tone.accent,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                count,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: tone.onContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Text(
                      strings.statsMissingOfItsTracks(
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
                      fraction: gap.tracks == 0 ? 0 : gap.missing / gap.tracks,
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
