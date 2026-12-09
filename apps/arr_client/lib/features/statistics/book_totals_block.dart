library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../home/dashboard/dashboard_logic.dart' show percentOf;
import 'book_statistics_logic.dart';
import 'stat_links.dart';
import 'totals_block.dart';

VoidCallback? missingBooksLink(StatLinks? links) => links?.library(
  const LibraryFilters(
    monitored: true,
    states: {ItemState.missing, ItemState.partial},
  ),
);

class BookTotalsBlock extends StatelessWidget {
  const BookTotalsBlock({required this.stats, this.links, super.key});

  final BookStats stats;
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
          label: strings.statsTileAuthors,
          open: everything,
          hint: strings.statsOpenBookLibrary,
          value: stats.authorCount,
          detail: strings.statsTileAuthorsDetail,
        ),
        StatTile(
          tone: ItemState.downloaded,
          icon: Icons.bookmark_outline,
          label: strings.statsTileMonitoredAuthors,
          open: links?.library(const LibraryFilters(monitored: true)),
          value: stats.monitoredAuthors,
          detail: strings.statsTileMonitoredAuthorsDetail(
            percentText(
              context,
              percentOf(stats.monitoredAuthors, stats.authorCount),
            ),
          ),
        ),
        StatTile(
          tone: ItemState.downloading,
          icon: Icons.book_outlined,
          label: strings.statsTileBooks,
          open: everything,
          hint: strings.statsOpenBookLibrary,
          value: stats.bookCount,
          detail: strings.statsTileBooksDetail,
        ),
        StatTile(
          tone: ItemState.downloaded,
          icon: ItemState.downloaded.stateIcon,
          label: strings.statsTileBooksOnDisk,
          open: links?.state({ItemState.downloaded, ItemState.partial}),
          value: stats.booksOnDisk,
          detail: strings.statsTileBooksOnDiskDetail(
            percentText(context, stats.percentOnDisk),
          ),
        ),
        StatTile(
          tone: ItemState.missing,
          icon: ItemState.missing.stateIcon,
          label: strings.statsTileMissingBooks,
          open: missingBooksLink(links),
          value: stats.missingBooks,
          detail: strings.statsTileMissingBooksDetail,
        ),
        StatTile(
          tone: ItemState.needsAttention,
          icon: Icons.storage_outlined,
          label: strings.statsTileSize,
          open: everything,
          hint: strings.statsOpenBookLibrary,
          text: formatBytes(context, stats.sizeOnDisk),
          detail: strings.statsTileSizeDetailBooks(
            formatBytes(context, stats.averageBookSize),
          ),
        ),
      ],
    );
  }
}
