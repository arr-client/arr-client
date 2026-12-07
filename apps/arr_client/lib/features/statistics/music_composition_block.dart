library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../home/dashboard/dashboard_logic.dart' show percentOf;
import 'chart_card.dart';
import 'chart_cards.dart';
import 'group_chart.dart';
import 'music_statistics_logic.dart';
import 'stat_links.dart';
import 'statistics_logic.dart';
import 'totals_block.dart';

class MusicCompositionBlock extends StatelessWidget {
  const MusicCompositionBlock({
    required this.stats,
    required this.profiles,
    required this.tags,
    this.links,
    super.key,
  });

  final MusicStats stats;
  final Map<int, String> profiles;
  final Map<int, String> tags;
  final StatLinks? links;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final tracks = stats.tracksOnDisk + stats.missingTracks;

    Widget ranked(
      String title,
      List<StatGroup> groups,
      String Function(Object key) name, {
      VoidCallback? Function(Object key)? open,
    }) => rankedCard(
      context,
      title: title,
      groups: groups,
      name: name,
      open: open,
      openLabel: strings.statsOpenArtistsIn,
      countHeading: strings.statsColArtists,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        partsCard(context, strings.statsChartMusicTracks, [
          statPart(
            context,
            strings.statsMusicOnDisk,
            stats.tracksOnDisk,
            ItemState.downloaded.stateIcon,
            colors.downloaded,
            tracks,
            open: links?.state({ItemState.downloaded, ItemState.partial}),
            openLabel: strings.statsOpenTracksOnDisk(stats.tracksOnDisk),
          ),
          statPart(
            context,
            strings.statsMusicMissing,
            stats.missingTracks,
            ItemState.missing.stateIcon,
            colors.missing,
            tracks,
            open: links?.quick('missing'),
            openLabel: strings.statsOpenTracksMissing(stats.missingTracks),
          ),
        ]),
        ranked(
          strings.statsChartArtistProfiles,
          stats.byProfile,
          (key) => profiles[key] ?? strings.statsUnnamedProfile(key as int),
          open: (key) => links?.profile(key as int),
        ),
        _SizeCard(stats: stats, links: links),
        ranked(
          strings.statsChartArtistTypes,
          stats.byType,
          (key) => '$key',
          open: (key) => links?.facet(facetArtistType, key as String),
        ),
        ranked(
          strings.statsChartArtistTags,
          stats.byTag,
          (key) => tags[key] ?? strings.statsUnnamedTag(key as int),
          open: (key) => links?.tag(key as int),
        ),
      ],
    );
  }
}

class _SizeCard extends StatelessWidget {
  const _SizeCard({required this.stats, this.links});

  final MusicStats stats;
  final StatLinks? links;

  @override
  Widget build(BuildContext context) {
    final rows = stats.biggest;
    if (rows.isEmpty) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    final palette = ChartPalette.ofContext(context);
    final total = stats.sizeOnDisk;
    final slices = [
      for (final row in rows)
        ChartSlice(
          label: row.title,
          count: row.size,
          share: percentText(context, percentOf(row.size, total)),
          valueText: strings.statsSizeShare(
            formatBytes(context, row.size),
            percentText(context, percentOf(row.size, total)),
          ),
          color: palette.at(0),
          open: links?.library(LibraryFilters(text: row.title)),
          openLabel: strings.statsTileOpen(row.title),
        ),
    ];
    return ChartCard(
      title: strings.statsChartArtistSize,
      chart: GroupBars(slices: slices),
      columns: [
        strings.statsColName,
        strings.statsColTracks,
        strings.statsColSize,
      ],
      rows: [
        for (final row in rows)
          [
            row.title,
            countText(context, row.files),
            formatBytes(context, row.size),
          ],
      ],
    );
  }
}
