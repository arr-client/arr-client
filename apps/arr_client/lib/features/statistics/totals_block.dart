library;

import 'package:core/core.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'stat_links.dart';
import 'statistics_logic.dart';

String percentText(BuildContext context, int percent) =>
    NumberFormat.percentPattern(Localizations.localeOf(context).toString())
        .format(percent / 100);

String countText(BuildContext context, int count) =>
    NumberFormat.decimalPattern(Localizations.localeOf(context).toString())
        .format(count);

class TotalsBlock extends StatelessWidget {
  const TotalsBlock({required this.stats, this.links, super.key});

  final LibraryStats stats;
  final StatLinks? links;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final everything = links?.library();
    final tiles = [
      StatTile(
        tone: ItemState.downloading,
        icon: Icons.tv,
        open: everything,
        hint: strings.statsOpenSeriesLibrary,
        label: strings.statsTileSeries,
        value: stats.seriesCount,
        detail: strings.statsTileSeriesDetail(
          stats.monitoredSeries,
          stats.completeSeries,
        ),
      ),
      StatTile(
        tone: ItemState.unreleased,
        icon: Icons.layers_outlined,
        open: everything,
        hint: strings.statsOpenSeriesLibrary,
        label: strings.statsTileSeasons,
        value: stats.seasonCount,
        detail: strings.statsTileSeasonsDetail(stats.completeSeasons),
      ),
      StatTile(
        tone: ItemState.partial,
        icon: Icons.format_list_numbered,
        open: everything,
        hint: strings.statsOpenSeriesLibrary,
        label: strings.statsTileEpisodes,
        value: stats.totalEpisodes,
        detail: strings.statsTileEpisodesDetail(stats.monitoredEpisodes),
      ),
      StatTile(
        tone: ItemState.downloaded,
        icon: ItemState.downloaded.stateIcon,
        open: everything,
        hint: strings.statsOpenSeriesLibrary,
        label: strings.statsTileFiles,
        value: stats.episodeFiles,
        detail: strings.statsTileFilesDetail(
          percentText(context, stats.percentOfAll),
        ),
      ),
      StatTile(
        tone: ItemState.missing,
        icon: ItemState.missing.stateIcon,
        open: links?.openWanted,
        label: strings.statsTileMissing,
        value: stats.missing,
        detail: strings.statsTileMissingDetail(
          percentText(context, stats.percentComplete),
        ),
      ),
      StatTile(
        tone: ItemState.needsAttention,
        icon: Icons.storage_outlined,
        open: everything,
        hint: strings.statsOpenSeriesLibrary,
        label: strings.statsTileSize,
        text: formatBytes(context, stats.sizeOnDisk),
        detail: strings.statsTileSizeDetail(
          formatBytes(context, stats.averageEpisodeSize),
        ),
      ),
    ];
    return StatTileGrid(tiles: tiles);
  }
}

class StatTileGrid extends StatelessWidget {
  const StatTileGrid({required this.tiles, super.key});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final columns = scale > 1.3 ? 1 : (constraints.maxWidth >= 600 ? 3 : 2);
        const gap = 8.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final tile in tiles) SizedBox(width: width, child: tile),
          ],
        );
      },
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({
    required this.tone,
    required this.icon,
    required this.label,
    required this.detail,
    this.value,
    this.text,
    this.open,
    this.hint,
    super.key,
  });

  final VoidCallback? open;
  final String? hint;

  final ItemState tone;
  final IconData icon;
  final String label;
  final int? value;
  final String? text;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = tone.tone(context);
    final shown = text ?? countText(context, value ?? 0);
    return Semantics(
      container: true,
      button: open != null,
      label: strings.statsTileSentence(label, shown, detail),
      hint: open == null ? null : hint ?? strings.statsTileOpen(label),
      onTap: open,
      excludeSemantics: true,
      child: Material(
        color: colors.container,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: open,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: colors.onContainer),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          icon,
                          size: MediaQuery.textScalerOf(context).scale(20),
                          color: colors.accent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            label,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        if (open != null)
                          Icon(Icons.chevron_right, color: colors.onContainer),
                      ],
                    ),
                    Text(shown, style: theme.textTheme.displaySmall),
                    Text(detail, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
