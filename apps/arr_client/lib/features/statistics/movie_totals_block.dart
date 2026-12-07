library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'movie_statistics_logic.dart';
import 'stat_links.dart';
import 'totals_block.dart';

class MovieTotalsBlock extends StatelessWidget {
  const MovieTotalsBlock({required this.stats, this.links, super.key});

  final MovieStats stats;
  final StatLinks? links;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final everything = links?.library();
    return StatTileGrid(
      tiles: [
        StatTile(
          tone: ItemState.downloading,
          icon: Icons.movie_outlined,
          label: strings.statsTileMovies,
          open: everything,
          hint: strings.statsOpenMovieLibrary,
          value: stats.movieCount,
          detail: strings.statsTileMoviesDetail(stats.monitoredMovies),
        ),
        StatTile(
          tone: ItemState.downloaded,
          icon: ItemState.downloaded.stateIcon,
          label: strings.statsTileOnDisk,
          open: links?.quick('downloaded'),
          value: stats.onDisk,
          detail: strings.statsTileOnDiskDetail(
            percentText(context, stats.percentOnDisk),
          ),
        ),
        StatTile(
          tone: ItemState.missing,
          icon: ItemState.missing.stateIcon,
          label: strings.statsTileMissing,
          open: links?.openWanted,
          value: stats.missing,
          detail: strings.statsTileMissingDetail(
            percentText(context, stats.percentComplete),
          ),
        ),
        StatTile(
          tone: ItemState.downloading,
          icon: ItemState.downloading.stateIcon,
          label: strings.statsTileDownloading,
          open: links?.state({ItemState.downloading}),
          value: stats.downloading,
          detail: strings.statsTileDownloadingDetail,
        ),
        StatTile(
          tone: ItemState.needsAttention,
          icon: ItemState.needsAttention.stateIcon,
          label: strings.statsTileNeedsAttention,
          open: links?.state({ItemState.needsAttention}),
          value: stats.needsAttention,
          detail: strings.statsTileNeedsAttentionDetail,
        ),
        StatTile(
          tone: ItemState.unreleased,
          icon: ItemState.unreleased.stateIcon,
          label: strings.statsTileNotReleased,
          open: links?.state({ItemState.unreleased}),
          value: stats.notReleased,
          detail: strings.statsTileNotReleasedDetail,
        ),
        StatTile(
          tone: ItemState.unmonitored,
          icon: ItemState.unmonitored.stateIcon,
          label: strings.statsTileUnmonitored,
          open: links?.state({ItemState.unmonitored}),
          value: stats.unmonitored,
          detail: strings.statsTileUnmonitoredDetail,
        ),
        StatTile(
          tone: ItemState.needsAttention,
          icon: Icons.storage_outlined,
          label: strings.statsTileSize,
          open: everything,
          hint: strings.statsOpenMovieLibrary,
          text: formatBytes(context, stats.sizeOnDisk),
          detail: strings.statsTileSizeDetailMovies(
            formatBytes(context, stats.averageFileSize),
          ),
        ),
      ],
    );
  }
}
