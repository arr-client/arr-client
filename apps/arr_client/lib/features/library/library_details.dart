library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../home/dashboard/dashboard_logic.dart' show percentOf;
import 'library_tiles.dart';
import 'state_appearance.dart';

final class DetailLine {
  const DetailLine({
    required this.detail,
    required this.icon,
    required this.text,
    required this.spoken,
  });

  final LibraryDetail detail;
  final IconData icon;
  final String text;
  final String spoken;
}

List<DetailLine> detailLines(
  BuildContext context,
  LibraryItem item,
  LibraryDisplay display,
  LibraryNames names, {
  required Iterable<LibraryDetail> among,
}) {
  final strings = AppLocalizations.of(context);
  final series = item is Series ? item : null;
  String short(DateTime at) =>
      MaterialLocalizations.of(context).formatShortDate(at.toLocal());
  final lines = <DetailLine>[];
  for (final detail in among) {
    if (!display.shows(detail)) continue;
    final line = switch (detail) {
      LibraryDetail.monitored => () {
        final text = item.monitored
            ? strings.libraryFactMonitored
            : strings.libraryFactUnmonitored;
        return DetailLine(
          detail: detail,
          icon: item.monitored ? Icons.bookmark : Icons.bookmark_border,
          text: text,
          spoken: text,
        );
      }(),
      LibraryDetail.network => switch (series?.network) {
        final network? when network.isNotEmpty => DetailLine(
          detail: detail,
          icon: Icons.tv,
          text: network,
          spoken: strings.libraryDetailNetwork(network),
        ),
        _ => null,
      },
      LibraryDetail.qualityProfile =>
        switch (names.profiles[item.qualityProfileId]) {
          final name? => DetailLine(
            detail: detail,
            icon: Icons.high_quality_outlined,
            text: name,
            spoken: strings.libraryDetailProfile(name),
          ),
          _ => null,
        },
      LibraryDetail.previousAiring => switch (series?.previousAiring) {
        final at? => DetailLine(
          detail: detail,
          icon: Icons.event_available_outlined,
          text: strings.libraryFactPreviousAiring(short(at)),
          spoken: strings.libraryFactPreviousAiring(short(at)),
        ),
        _ => null,
      },
      LibraryDetail.added => switch (item.addedAt) {
        final at? => DetailLine(
          detail: detail,
          icon: Icons.add_circle_outline,
          text: strings.libraryFactAdded(short(at)),
          spoken: strings.libraryFactAdded(short(at)),
        ),
        _ => null,
      },
      LibraryDetail.seasons => switch (series?.seasonCount) {
        final count? => DetailLine(
          detail: detail,
          icon: Icons.layers_outlined,
          text: strings.libraryFactSeasons(count),
          spoken: strings.libraryFactSeasons(count),
        ),
        _ => null,
      },
      LibraryDetail.path => switch (item.path) {
        final path? when path.isNotEmpty => DetailLine(
          detail: detail,
          icon: Icons.folder_outlined,
          text: path,
          spoken: strings.libraryDetailPath(path),
        ),
        _ => null,
      },
      LibraryDetail.size =>
        item.sizeOnDisk > 0
            ? DetailLine(
                detail: detail,
                icon: Icons.storage_outlined,
                text: formatBytes(context, item.sizeOnDisk),
                spoken: strings.libraryDetailSize(
                  formatBytes(context, item.sizeOnDisk),
                ),
              )
            : null,
      LibraryDetail.tags => () {
        final tags = [for (final id in item.tagIds) ?names.tags[id]]..sort();
        if (tags.isEmpty) return null;
        final joined = tags.join(', ');
        return DetailLine(
          detail: detail,
          icon: Icons.sell_outlined,
          text: joined,
          spoken: strings.libraryDetailTags(joined),
        );
      }(),
      _ => null,
    };
    if (line != null) lines.add(line);
  }
  return lines;
}

final class TileProgress {
  const TileProgress({
    required this.files,
    required this.episodes,
    required this.downloading,
    required this.state,
  });

  final int files;
  final int episodes;
  final int downloading;
  final ItemState state;

  int get percent => progressPercent(files, episodes);
}

int progressPercent(int files, int episodes) =>
    episodes <= 0 ? 100 : percentOf(files, episodes);

ItemState progressStateOf({
  required int files,
  required int episodes,
  required int downloading,
  required bool monitored,
}) {
  if (downloading > 0) return ItemState.downloading;
  if (files >= episodes) return ItemState.downloaded;
  return monitored ? ItemState.missing : ItemState.unmonitored;
}

TileProgress? progressOf(LibraryItem item, [int downloading = 0]) =>
    switch (item) {
      Series(:final episodeFileCount, :final episodeCount, :final monitored) =>
        TileProgress(
          files: episodeFileCount,
          episodes: episodeCount,
          downloading: downloading,
          state: progressStateOf(
            files: episodeFileCount,
            episodes: episodeCount,
            downloading: downloading,
            monitored: monitored,
          ),
        ),
      _ => null,
    };

String progressSpoken(BuildContext context, TileProgress progress) {
  final strings = AppLocalizations.of(context);
  return progress.downloading > 0
      ? strings.libraryFactProgressDownloading(
          progress.percent,
          progress.files,
          progress.episodes,
          progress.downloading,
        )
      : strings.libraryFactProgress(
          progress.percent,
          progress.files,
          progress.episodes,
        );
}

String progressShort(BuildContext context, TileProgress progress) {
  final strings = AppLocalizations.of(context);
  return progress.downloading > 0
      ? strings.libraryFactProgressShortDownloading(
          progress.percent,
          progress.files,
          progress.episodes,
          progress.downloading,
        )
      : strings.libraryFactProgressShort(
          progress.percent,
          progress.files,
          progress.episodes,
        );
}

class DetailRow extends StatelessWidget {
  const DetailRow({
    required this.icon,
    required this.text,
    this.lines = 1,
    super.key,
  });

  final IconData icon;
  final String text;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: tileIconSize(context), color: color),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text,
            maxLines: lines,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

const progressBarHeight = 6.0;

const progressGap = 2.0;

double progressHeight(BuildContext context, {int lines = 1}) =>
    progressBarHeight +
    progressGap +
    lines * tileLine(context, Theme.of(context).textTheme.bodySmall!);

class ProgressDetail extends StatelessWidget {
  const ProgressDetail({required this.fact, this.lines = 1, super.key});

  final TileProgress fact;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = fact.state.tone(context);
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(progressBarHeight / 2),
            child: LinearProgressIndicator(
              value: fact.percent / 100,
              minHeight: progressBarHeight,
              color: tone.accent,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: progressGap),
          Text(
            progressShort(context, fact),
            maxLines: lines,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class PosterProgress extends StatelessWidget {
  const PosterProgress({required this.fact, super.key});

  final TileProgress fact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppLocalizations.of(context);
    final tone = fact.state.tone(context);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface.withValues(alpha: 0.92),
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 3, 4, 3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(progressBarHeight / 2),
                child: LinearProgressIndicator(
                  value: fact.percent / 100,
                  minHeight: progressBarHeight,
                  color: tone.accent,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                ),
              ),
              const SizedBox(height: progressGap),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 4,
                children: [
                  Icon(
                    fact.state.icon,
                    size: tileIconSize(context),
                    color: tone.accent,
                  ),
                  Text(
                    fact.downloading > 0
                        ? strings.libraryProgressBadgeDownloading(
                            fact.files,
                            fact.downloading,
                            fact.episodes,
                          )
                        : strings.libraryProgressBadge(
                            fact.files,
                            fact.episodes,
                          ),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SearchAction extends StatelessWidget {
  const SearchAction({required this.title, required this.onSearch, super.key});

  final String title;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: AppLocalizations.of(context).libraryDetailSearch(title),
    constraints: const BoxConstraints.tightFor(width: 48, height: 48),
    onPressed: onSearch,
    icon: const Icon(Icons.search),
  );
}
