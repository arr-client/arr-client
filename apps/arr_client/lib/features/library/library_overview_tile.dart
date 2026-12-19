library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'library_details.dart';
import 'library_downloads.dart' show MovieDownload;
import 'library_entry.dart';
import 'library_tiles.dart';

const overviewPlotLines = 3;

class LibraryOverviewTile extends StatelessWidget {
  const LibraryOverviewTile({
    required this.entry,
    required this.artwork,
    required this.display,
    required this.names,
    required this.onTap,
    this.onLongPress,
    this.onSearch,
    this.selected,
    this.instanceName,
    this.news,
    this.downloading = 0,
    this.download,
    this.current = false,
    this.now,
    super.key,
  });

  final LibraryEntry entry;
  final ArtworkLoader artwork;
  final LibraryDisplay display;
  final LibraryNames names;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onSearch;

  final bool? selected;
  final String? instanceName;
  final SeriesNews? news;
  final int downloading;
  final MovieDownload? download;
  final bool current;
  final DateTime? now;

  static double posterWidth(PosterSize size) => switch (size) {
    PosterSize.small => 64,
    PosterSize.medium => 88,
    PosterSize.large => 112,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = entry.item;
    final width = posterWidth(display.posterSize);
    final lines = detailLines(
      context,
      item,
      display,
      names,
      among: LibraryDisplay.offered(
        LibraryLayout.overview,
        kind: item.ref.kind,
      ),
      now: now,
    );
    final progress = tileProgress(item, display, downloading, download);
    final plot = item.overview?.trim();
    final hasPlot = plot != null && plot.isNotEmpty;
    final searching = onSearch != null && selected == null;
    final lineCount = tileStateLines(context);
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: TileFrame(
            state: tileState(item, download),
            label: [
              item.title,
              ...tileCredits(item),
              if (item.year case final year?) tileYear(context, year),
              tileStateWord(context, tileState(item, download), news),
              tileStatusSpoken(context, item),
              if (news case SeriesNews(hasNew: true, :final newCount))
                NewMarker.spoken(UiLocalizations.of(context), newCount),
              for (final line in lines) line.spoken,
              if (progress != null) progressSpoken(context, progress),
              if (hasPlot) plot,
              instanceName,
            ],
            onTap: onTap,
            onLongPress: onLongPress,
            selected: selected,
            current: current,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: width,
                    height: width * 1.5,
                    child: MarkedPoster(
                      selected: selected,
                      poster: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: ArtworkPoster(
                          kind: item.ref.kind,
                          images: item.images,
                          artwork: artwork,
                          width: width,
                          title: item.title,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: width * 1.5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(item.title, style: theme.textTheme.titleMedium),
                          if (item is Book) TileCredits(item, lines: 3),
                          if (item.year case final year? when item is! Book)
                            Text(
                              tileYear(context, year),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          const SizedBox(height: 2),
                          TileStateLine(
                            tileState(item, download),
                            lines: lineCount,
                            caughtUp: news?.caughtUp ?? false,
                          ),
                          if (tileStatusWord(context, item) != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: TileStatusLine(item, lines: lineCount),
                            ),
                          if (news case SeriesNews(
                            hasNew: true,
                            :final newCount,
                          ))
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: NewMarker(count: newCount),
                              ),
                            ),
                          if (hasPlot)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                plot,
                                maxLines: overviewPlotLines,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                          for (final line in lines)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: DetailRow(
                                icon: line.icon,
                                text: line.text,
                                lines: 100,
                              ),
                            ),
                          if (progress != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: ProgressDetail(fact: progress, lines: 3),
                            ),
                          if (instanceName case final name?)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                name,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          if (searching) const SizedBox(height: 48),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (searching)
          PositionedDirectional(
            end: 20,
            bottom: 12,
            child: SearchAction(title: item.title, onSearch: onSearch!),
          ),
      ],
    );
  }
}
