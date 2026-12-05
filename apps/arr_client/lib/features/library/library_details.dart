library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'library_tiles.dart';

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

ProgressFact? progressOf(LibraryItem item) => switch (item) {
  Series(:final episodeFileCount, :final episodeCount) => ProgressFact(
    files: episodeFileCount,
    episodes: episodeCount,
  ),
  _ => null,
};

String progressSpoken(BuildContext context, ProgressFact fact) =>
    AppLocalizations.of(context)
        .libraryFactProgress(fact.percent, fact.files, fact.episodes);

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
  const ProgressDetail({
    required this.state,
    required this.fact,
    this.lines = 1,
    super.key,
  });

  final ItemState state;
  final ProgressFact fact;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppLocalizations.of(context);
    final tone = state.tone(context);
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
            strings.libraryFactProgressShort(
              fact.percent,
              fact.files,
              fact.episodes,
            ),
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
