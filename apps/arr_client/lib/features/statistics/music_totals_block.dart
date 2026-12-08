library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../home/dashboard/dashboard_logic.dart' show percentOf;
import 'music_statistics_logic.dart';
import 'stat_links.dart';
import 'totals_block.dart';

class MusicTotalsBlock extends StatelessWidget {
  const MusicTotalsBlock({required this.stats, this.links, super.key});

  final MusicStats stats;
  final StatLinks? links;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final everything = links?.library();
    return StatTileGrid(
      tiles: [
        StatTile(
          tone: ItemState.downloading,
          icon: Icons.person_outline,
          label: strings.statsTileArtists,
          open: everything,
          hint: strings.statsOpenMusicLibrary,
          value: stats.artistCount,
          detail: strings.statsTileArtistsDetail,
        ),
        StatTile(
          tone: ItemState.downloaded,
          icon: Icons.bookmark_outline,
          label: strings.statsTileMonitoredArtists,
          open: links?.library(const LibraryFilters(monitored: true)),
          value: stats.monitoredArtists,
          detail: strings.statsTileMonitoredArtistsDetail(
            percentText(
              context,
              percentOf(stats.monitoredArtists, stats.artistCount),
            ),
          ),
        ),
        StatTile(
          tone: ItemState.downloading,
          icon: Icons.album_outlined,
          label: strings.statsTileAlbums,
          open: everything,
          hint: strings.statsOpenMusicLibrary,
          value: stats.albumCount,
          detail: strings.statsTileAlbumsDetail(stats.trackCount),
        ),
        StatTile(
          tone: ItemState.downloaded,
          icon: ItemState.downloaded.stateIcon,
          label: strings.statsTileTracksOnDisk,
          open: links?.state({ItemState.downloaded, ItemState.partial}),
          value: stats.tracksOnDisk,
          detail: strings.statsTileTracksOnDiskDetail(
            percentText(context, stats.percentOnDisk),
          ),
        ),
        StatTile(
          tone: ItemState.missing,
          icon: ItemState.missing.stateIcon,
          label: strings.statsTileMissingTracks,
          open: links?.quick('missing'),
          value: stats.missingTracks,
          detail: strings.statsTileMissingTracksDetail,
        ),
        StatTile(
          tone: ItemState.needsAttention,
          icon: Icons.storage_outlined,
          label: strings.statsTileSize,
          open: everything,
          hint: strings.statsOpenMusicLibrary,
          text: formatBytes(context, stats.sizeOnDisk),
          detail: strings.statsTileSizeDetailMusic(
            formatBytes(context, stats.averageTrackSize),
          ),
        ),
      ],
    );
  }
}
