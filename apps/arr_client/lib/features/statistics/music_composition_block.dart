library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../home/dashboard/dashboard_logic.dart' show percentOf;
import 'chart_card.dart';
import 'chart_cards.dart';
import 'group_chart.dart';
import 'music_missing_card.dart';
import 'music_statistics_logic.dart';
import 'stat_links.dart';
import 'statistics_logic.dart';
import 'totals_block.dart';

class MusicCompositionBlock extends StatelessWidget {
  const MusicCompositionBlock({
    required this.stats,
    required this.profiles,
    required this.tags,
    this.albumTypes = const [],
    this.albumTypesState = const [],
    this.links,
    this.openArtist,
    super.key,
  });

  final MusicStats stats;
  final Map<int, String> profiles;
  final Map<int, String> tags;
  final List<AlbumTypeCount> albumTypes;
  final List<Widget> albumTypesState;
  final StatLinks? links;
  final ValueChanged<ArtistGap>? openArtist;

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
        ], countHeading: strings.statsColTracks),
        MostMissingCard(stats: stats, open: openArtist),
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
        ...albumTypesState,
        _AlbumTypesCard(types: albumTypes),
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

String albumTypeText(AppLocalizations strings, String type) => switch (type) {
  'Album' => strings.statsAlbumTypeAlbum,
  'EP' => strings.statsAlbumTypeEp,
  'Single' => strings.statsAlbumTypeSingle,
  'Broadcast' => strings.statsAlbumTypeBroadcast,
  'Other' => strings.statsAlbumTypeOther,
  _ => type,
};

class _AlbumTypesCard extends StatelessWidget {
  const _AlbumTypesCard({required this.types});

  final List<AlbumTypeCount> types;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final sorted = [...types]
      ..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        return byCount != 0 ? byCount : a.type.compareTo(b.type);
      });
    return linesCard(
      context,
      title: strings.statsChartAlbumTypes,
      countHeading: strings.statsColAlbums,
      lines: [
        for (final type in sorted)
          StatLine(label: albumTypeText(strings, type.type), count: type.count),
      ],
    );
  }
}

class AlbumTypesFailure extends StatelessWidget {
  const AlbumTypesFailure({
    required this.name,
    required this.failure,
    required this.onRetry,
    super.key,
  });

  final String name;
  final ServiceFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tooLarge = switch (failure) {
      MalformedResponse(:final tooLarge) => tooLarge,
      _ => false,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        Icons.error_outline,
                        color: theme.colorScheme.error,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tooLarge
                            ? strings.statsAlbumTypesTooLarge
                            : failureMessage(context, failure),
                      ),
                    ),
                  ],
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: onRetry,
                  child: Text(
                    UiLocalizations.of(context).retry,
                    semanticsLabel: strings.calendarRetryService(name),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
