library;

import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'library_details.dart';
import 'library_downloads.dart' show MovieDownload;
import 'library_entry.dart';
import 'state_appearance.dart';

double tileLine(BuildContext context, TextStyle style) =>
    (MediaQuery.textScalerOf(context).scale(style.fontSize ?? 14) *
            (style.height ?? 1.5))
        .ceilToDouble();

double tileIconSize(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14);

int _factLines(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) > 14 * 1.3 ? 3 : 2;

int _detailLines(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) > 14 * 1.3 ? 4 : 2;

int tileStateLines(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) > 14 * 1.3 ? 2 : 1;

class TileFrame extends StatelessWidget {
  const TileFrame({
    required this.label,
    required this.onTap,
    required this.onLongPress,
    required this.selected,
    required this.current,
    required this.child,
    super.key,
  });

  final List<String?> label;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  final bool? selected;

  final bool current;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final barred = selected != null && onTap == null;
    return Semantics(
      button: true,
      enabled: barred ? false : null,
      checked: selected,
      selected: current ? true : null,
      label: label.nonNulls.join(', '),
      onTap: onTap,
      onLongPress: onLongPress,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: current
                ? Theme.of(context).colorScheme.secondaryContainer
                : null,
          ),
          child: Opacity(opacity: barred ? 0.4 : 1, child: child),
        ),
      ),
    );
  }
}

class StateCornerChip extends StatelessWidget {
  const StateCornerChip({
    required this.state,
    required this.word,
    required this.limit,
    super.key,
  });

  final ItemState state;
  final String word;
  final double limit;

  static const stackBelow = 112.0;

  @override
  Widget build(BuildContext context) {
    const cinema = CinemaColors.dark;
    final tone = ItemStateColors.dark.of(state);
    final stacked = limit + 8 < stackBelow;
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: cinema.text, letterSpacing: 0);
    return ExcludeSemantics(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: math.max(limit, 0)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: cinema.scrim,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            child: stacked
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(state.icon, size: 14, color: tone.accent),
                      Text(
                        word,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        textScaler: TextScaler.noScaling,
                        style: style,
                      ),
                    ],
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(state.icon, size: 14, color: tone.accent),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          word,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textScaler: TextScaler.noScaling,
                          style: style,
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

class MarkedPoster extends StatelessWidget {
  const MarkedPoster({
    required this.selected,
    required this.poster,
    this.news,
    this.progress,
    this.state,
    this.word,
    this.width = 0,
    super.key,
  });

  final bool? selected;
  final Widget poster;
  final SeriesNews? news;
  final TileProgress? progress;
  final ItemState? state;
  final String? word;
  final double width;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final selected = this.selected;
    return Stack(
      fit: StackFit.expand,
      children: [
        poster,
        if (progress case final progress?)
          Align(
            alignment: Alignment.bottomCenter,
            child: PosterProgress(fact: progress),
          ),
        if (selected != null)
          Align(
            alignment: AlignmentDirectional.topStart,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  selected ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: selected ? colors.primary : colors.onSurface,
                ),
              ),
            ),
          ),
        if (state != null || (news?.hasNew ?? false))
          Align(
            alignment: AlignmentDirectional.topEnd,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 4,
                children: [
                  if (state case final state? when word != null)
                    StateCornerChip(
                      state: state,
                      word: word!,
                      limit: width - 8,
                    ),
                  if (news case SeriesNews(hasNew: true, :final newCount))
                    NewMarker(count: newCount),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class TileStateLine extends StatelessWidget {
  const TileStateLine(
    this.state, {
    this.lines = 1,
    this.caughtUp = false,
    super.key,
  });

  final ItemState state;
  final int lines;
  final bool caughtUp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(
          state.icon,
          size: tileIconSize(context),
          color: state.tone(context).accent,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            caughtUp
                ? UiLocalizations.of(context).caughtUp
                : state.label(AppLocalizations.of(context)),
            maxLines: lines,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

IconData tileStatusIcon(SeriesStatus status) => switch (status) {
  SeriesStatus.continuing => Icons.play_circle_outline,
  SeriesStatus.ended => Icons.stop_circle_outlined,
  SeriesStatus.upcoming => Icons.schedule,
  SeriesStatus.deleted => Icons.delete_outline,
  SeriesStatus.unknown => Icons.help_outline,
};

String? tileStatusWord(BuildContext context, LibraryItem item) {
  final strings = AppLocalizations.of(context);
  return switch (item) {
    Series(:final status) => switch (status) {
      SeriesStatus.continuing => strings.libraryStatusContinuing,
      SeriesStatus.ended => strings.libraryStatusEnded,
      SeriesStatus.upcoming => strings.libraryStatusUpcoming,
      SeriesStatus.deleted => strings.libraryStatusDeleted,
      SeriesStatus.unknown => null,
    },
    Artist(:final status) || Author(:final status) => switch (status) {
      SeriesStatus.continuing => strings.libraryStatusContinuing,
      SeriesStatus.ended => strings.libraryStatusEnded,
      _ => null,
    },
    Movie(:final belowCutoff) when belowCutoff => UiLocalizations.of(
      context,
    ).belowCutoff,
    _ => null,
  };
}

String? tileStatusSpoken(BuildContext context, LibraryItem item) {
  final word = tileStatusWord(context, item);
  if (word == null) return null;
  final strings = AppLocalizations.of(context);
  return switch (item) {
    Movie() => word,
    Artist() => strings.libraryStatusSpokenArtist(word),
    Author() => strings.libraryStatusSpokenAuthor(word),
    _ => strings.libraryStatusSpoken(word),
  };
}

double tileStatusHeight(BuildContext context) => math.max(
  tileStateLines(context) *
      tileLine(context, Theme.of(context).textTheme.bodySmall!),
  tileIconSize(context),
);

class TileStatusLine extends StatelessWidget {
  const TileStatusLine(this.item, {this.lines = 1, super.key});

  final LibraryItem item;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final word = tileStatusWord(context, item);
    final status = switch (item) {
      Series(:final status) => status,
      Artist(:final status) || Author(:final status) => status,
      _ => null,
    };
    final theme = Theme.of(context);
    if (word != null && item is Movie) {
      return Row(
        children: [
          Icon(
            belowCutoffIcon,
            size: tileIconSize(context),
            color: context.belowCutoffTone.accent,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              word,
              maxLines: lines,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      );
    }
    if (word == null || status == null) return const SizedBox.shrink();
    final colour = theme.colorScheme.onSurfaceVariant;
    return Row(
      children: [
        Icon(
          tileStatusIcon(status),
          size: tileIconSize(context),
          color: colour,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            word,
            maxLines: lines,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: colour),
          ),
        ),
      ],
    );
  }
}

List<String> tileCredits(LibraryItem item) => switch (item) {
  Book(:final parentTitle, :final seriesTitle) => [
    ?parentTitle,
    if (seriesTitle != null && seriesTitle.isNotEmpty) seriesTitle,
  ],
  _ => const [],
};

int _creditSlots(MediaKind kind) => kind == MediaKind.book ? 2 : 0;

const _gridDefaults = LibraryDisplay(
  shown: {LibraryDetail.title, LibraryDetail.progress},
);

const _listDefaults = LibraryDisplay();

double _detailSlot(BuildContext context) => math.max(
  tileStateLines(context) *
      tileLine(context, Theme.of(context).textTheme.bodySmall!),
  tileIconSize(context),
);

double _nextSlot(BuildContext context) => math.max(
  _factLines(context) *
      tileLine(context, Theme.of(context).textTheme.bodySmall!),
  tileIconSize(context),
);

class LibraryGridTile extends StatelessWidget {
  const LibraryGridTile({
    required this.entry,
    required this.artwork,
    required this.width,
    required this.fact,
    this.factLabel,
    required this.onTap,
    this.onLongPress,
    this.onSearch,
    this.selected,
    this.instanceName,
    this.news,
    this.downloading = 0,
    this.download,
    this.showsFact = false,
    this.showsStatus = false,
    this.current = false,
    this.display = _gridDefaults,
    this.names = const LibraryNames(),
    this.now,
    super.key,
  });

  final LibraryEntry entry;
  final ArtworkLoader artwork;
  final double width;

  final SeriesNews? news;

  final int downloading;

  final MovieDownload? download;

  final bool showsFact;

  final bool showsStatus;

  final String? fact;

  final String? factLabel;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onSearch;

  final bool? selected;
  final String? instanceName;

  final bool current;

  final LibraryDisplay display;

  final LibraryNames names;

  final DateTime? now;

  static double height(
    BuildContext context,
    double width, {
    required bool showsInstance,
    bool showsFact = false,
    bool showsStatus = false,
    MediaKind kind = MediaKind.series,
    LibraryDisplay display = _gridDefaults,
  }) {
    return width * 1.5 +
        4 +
        _captionHeight(
          context,
          kind: kind,
          showsInstance: showsInstance,
          showsFact: showsFact,
          showsStatus: showsStatus,
          display: display,
        );
  }

  static double _captionHeight(
    BuildContext context, {
    required MediaKind kind,
    required bool showsInstance,
    required bool showsFact,
    required bool showsStatus,
    required LibraryDisplay display,
  }) {
    final text = Theme.of(context).textTheme;
    final shown = LibraryDisplay.captionDetails(
      LibraryLayout.grid,
      kind: kind,
    ).where(display.shows);
    final slots = shown.where((detail) => detail != LibraryDetail.next).length;
    return (display.shows(LibraryDetail.title)
            ? 2 * tileLine(context, text.bodyMedium!)
            : 0) +
        (showsStatus ? tileStatusHeight(context) : 0) +
        _creditSlots(kind) * tileLine(context, text.bodySmall!) +
        (showsFact
            ? _factLines(context) * tileLine(context, text.bodySmall!)
            : 0) +
        slots * _detailSlot(context) +
        (shown.contains(LibraryDetail.next) ? _nextSlot(context) : 0) +
        (showsInstance ? tileLine(context, text.labelSmall!) : 0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = entry.item;
    final lines = detailLines(
      context,
      item,
      display,
      names,
      among: LibraryDisplay.captionDetails(
        LibraryLayout.grid,
        kind: item.ref.kind,
      ),
      now: now,
    );
    final progress = tileProgress(item, display, downloading, download);
    final searching = onSearch != null && selected == null;
    final state = tileState(item, download);
    final tile = TileFrame(
      label: [
        item.title,
        ...tileCredits(item),
        if (item.year case final year?) tileYear(context, year),
        tileStateWord(context, state, news),
        if (showsStatus) tileStatusSpoken(context, item),
        if (news case SeriesNews(hasNew: true, :final newCount))
          NewMarker.spoken(UiLocalizations.of(context), newCount),
        factLabel ?? fact,
        for (final line in lines) line.spoken,
        if (progress != null) progressSpoken(context, progress),
        instanceName,
      ],
      onTap: onTap,
      onLongPress: onLongPress,
      selected: selected,
      current: current,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: MarkedPoster(
              selected: selected,
              news: news,
              progress: progress,
              state: state,
              word: tileStateWord(context, state, news),
              width: width,
              poster: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ArtworkPoster(
                  kind: item.ref.kind,
                  images: item.images,
                  artwork: artwork,
                  width: width,
                  title: item.title,
                  typographic: !display.shows(LibraryDetail.title),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: _captionHeight(
              context,
              kind: item.ref.kind,
              showsInstance: instanceName != null,
              showsFact: showsFact,
              showsStatus: showsStatus,
              display: display,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (display.shows(LibraryDetail.title))
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                if (_creditSlots(item.ref.kind) > 0)
                  SizedBox(
                    height:
                        _creditSlots(item.ref.kind) *
                        tileLine(context, theme.textTheme.bodySmall!),
                    child: TileCredits(item),
                  ),
                if (showsStatus)
                  SizedBox(
                    height: tileStatusHeight(context),
                    child: TileStatusLine(item, lines: tileStateLines(context)),
                  ),
                if (fact case final fact?)
                  Text(
                    fact,
                    maxLines: _factLines(context),
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                for (final detail in LibraryDisplay.captionDetails(
                  LibraryLayout.grid,
                  kind: item.ref.kind,
                ))
                  if (display.shows(detail))
                    SizedBox(
                      height: detail == LibraryDetail.next
                          ? _nextSlot(context)
                          : _detailSlot(context),
                      child: lines
                          .where((line) => line.detail == detail)
                          .map(
                            (line) => DetailRow(
                              icon: line.icon,
                              text: line.text,
                              lines: detail == LibraryDetail.next
                                  ? _factLines(context)
                                  : tileStateLines(context),
                            ),
                          )
                          .firstOrNull,
                    ),
                if (instanceName case final name?)
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (!searching) return tile;
    return Stack(
      children: [
        tile,
        PositionedDirectional(
          end: 4,
          top: width * 1.5 - 52,
          child: SearchAction(title: item.title, onSearch: onSearch!),
        ),
      ],
    );
  }
}

class LibraryListTile extends StatelessWidget {
  const LibraryListTile({
    required this.entry,
    required this.artwork,
    required this.fact,
    this.factLabel,
    required this.onTap,
    this.onLongPress,
    this.onSearch,
    this.selected,
    this.instanceName,
    this.news,
    this.downloading = 0,
    this.download,
    this.showsStatus = false,
    this.current = false,
    this.display = _listDefaults,
    this.names = const LibraryNames(),
    this.now,
    super.key,
  });

  final LibraryEntry entry;
  final ArtworkLoader artwork;

  final bool showsStatus;

  final String? fact;

  final String? factLabel;

  final SeriesNews? news;

  final int downloading;

  final MovieDownload? download;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onSearch;

  final bool? selected;
  final String? instanceName;

  final bool current;

  final LibraryDisplay display;

  final LibraryNames names;

  final DateTime? now;

  static const _posterWidth = 64.0;

  static double height(
    BuildContext context, {
    bool showsNews = false,
    bool showsFact = false,
    bool showsStatus = false,
    bool showsDownload = false,
    MediaKind kind = MediaKind.series,
    LibraryDisplay display = _listDefaults,
  }) {
    final text = Theme.of(context).textTheme;
    final showsDetails = LibraryDisplay.captionDetails(
      LibraryLayout.list,
      kind: kind,
    ).any(display.shows);
    final lines =
        2 * tileLine(context, text.bodyLarge!) +
        (showsFact || showsDetails ? _detailLines(context) : 1) *
            tileLine(context, text.bodySmall!) +
        math.max(tileLine(context, text.bodySmall!), tileIconSize(context)) +
        (showsStatus ? tileStatusHeight(context) : 0) +
        _creditSlots(kind) * tileLine(context, text.bodySmall!) +
        (kind != MediaKind.movie &&
                kind != MediaKind.book &&
                display.shows(LibraryDetail.progress)
            ? progressHeight(context, lines: tileStateLines(context))
            : 0) +
        (kind == MediaKind.movie && showsDownload
            ? progressHeight(context, lines: tileStateLines(context)) + 2
            : 0) +
        (showsNews ? tileMarkerHeight(context) : 0);
    return math.max(lines, _posterWidth * 1.5) + 16;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = entry.item;
    final lines = detailLines(
      context,
      item,
      display,
      names,
      among: LibraryDisplay.captionDetails(
        LibraryLayout.list,
        kind: item.ref.kind,
      ),
      now: now,
    );
    final progress = tileProgress(item, display, downloading, download);
    final searching = onSearch != null && selected == null;
    final details = [
      if (item.year case final year? when item is! Book)
        tileYear(context, year),
      ?fact,
      for (final line in lines) line.text,
      ?instanceName,
    ];
    final spokenDetails = [for (final line in lines) line.spoken];
    final tile = TileFrame(
      label: [
        item.title,
        ...tileCredits(item),
        if (item.year case final year?) tileYear(context, year),
        ?factLabel ?? fact,
        ...spokenDetails,
        ?instanceName,
        tileStateWord(context, tileState(item, download), news),
        if (showsStatus) tileStatusSpoken(context, item),
        if (news case SeriesNews(hasNew: true, :final newCount))
          NewMarker.spoken(UiLocalizations.of(context), newCount),
        if (progress != null) progressSpoken(context, progress),
      ],
      onTap: onTap,
      onLongPress: onLongPress,
      selected: selected,
      current: current,
      child: LayoutBuilder(
        builder: (context, constraints) => Padding(
          padding: EdgeInsetsDirectional.only(
            start: screenMargin(constraints.maxWidth),
            end: screenMargin(constraints.maxWidth) + (searching ? 48 : 0),
            top: 8,
            bottom: 8,
          ),
          child: Row(
            children: [
              SizedBox(
                width: _posterWidth,
                height: _posterWidth * 1.5,
                child: MarkedPoster(
                  selected: selected,
                  poster: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: ArtworkPoster(
                      kind: item.ref.kind,
                      images: item.images,
                      artwork: artwork,
                      width: _posterWidth,
                      title: item.title,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge,
                    ),
                    if (_creditSlots(item.ref.kind) > 0) TileCredits(item),
                    if (details.isNotEmpty)
                      Text(
                        details.join(' · '),
                        maxLines: fact != null || lines.isNotEmpty
                            ? _detailLines(context)
                            : 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    TileStateLine(
                      tileState(item, download),
                      caughtUp: news?.caughtUp ?? false,
                    ),
                    if (showsStatus)
                      SizedBox(
                        height: tileStatusHeight(context),
                        child: TileStatusLine(
                          item,
                          lines: tileStateLines(context),
                        ),
                      ),
                    if (progress != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: ProgressDetail(
                          fact: progress,
                          lines: tileStateLines(context),
                        ),
                      ),
                    if (news case final news?)
                      SizedBox(
                        height: tileMarkerHeight(context),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: news.hasNew
                              ? NewMarker(count: news.newCount)
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!searching) return tile;
    return Stack(
      children: [
        tile,
        PositionedDirectional(
          end: 4,
          top: 0,
          bottom: 0,
          child: Center(
            child: SearchAction(title: item.title, onSearch: onSearch!),
          ),
        ),
      ],
    );
  }
}

class TileCredits extends StatelessWidget {
  const TileCredits(this.item, {this.lines = 1, super.key});

  final LibraryItem item;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, credit) in tileCredits(item).indexed)
          Text(
            credit,
            maxLines: lines,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: index == 0
                  ? theme.colorScheme.onSurface
                  : theme.colorScheme.onSurfaceVariant,
              fontStyle: index == 0 ? null : FontStyle.italic,
            ),
          ),
      ],
    );
  }
}

double tileMarkerHeight(BuildContext context) =>
    math.max(
      tileLine(context, Theme.of(context).textTheme.bodyMedium!),
      tileIconSize(context),
    ) +
    8;

String tileStateWord(BuildContext context, ItemState state, SeriesNews? news) =>
    news != null && news.caughtUp
    ? UiLocalizations.of(context).caughtUp
    : state.label(AppLocalizations.of(context));

String tileYear(BuildContext context, int year) =>
    NumberFormat('0', Localizations.localeOf(context).toString()).format(year);
