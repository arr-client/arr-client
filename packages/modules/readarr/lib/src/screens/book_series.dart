library;

import 'dart:async';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import '../readarr_routes.dart';
import 'book_row.dart';
import 'book_row_controller.dart';
import 'book_series_controller.dart';
import 'detail_parts.dart';
import 'readarr_sources.dart';

const _target = 48.0;

const _coverWidth = 96.0;

const _tileWidth = 112.0;

const _gap = 12.0;

const _pad = 4.0;

const _spacing = 4.0;

const _chipPad = 6.0;

const _chipVertical = 2.0;

const _slack = 2.0;

BookSeriesKey? bookSeriesKeyOf(ReadarrSources sources, Book book) {
  final author = book.parent;
  if (author == null) return null;
  return BookSeriesKey(
    sources: sources,
    book: book.ref,
    author: author,
    seriesTitle: book.seriesTitle,
  );
}

class BookSeriesSection extends ConsumerWidget {
  const BookSeriesSection({
    required this.sources,
    required this.book,
    required this.isStale,
    super.key,
  });

  final ReadarrSources sources;

  final Book book;

  final bool isStale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = bookSeriesKeyOf(sources, book);
    if (key == null) return const SizedBox.shrink();
    final provider = bookSeriesProvider(key);
    final view = ref.watch(provider);
    final strings = ReadarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final controller = ref.read(provider.notifier);
    final named = book.seriesTitle != null;
    switch (view) {
      case ViewLoading() when !named:
        return const SizedBox.shrink();
      case ViewData(:final value) when !value.listed && !named:
        return const SizedBox.shrink();
      case _:
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(strings.bookSeries, top: 8),
        switch (view) {
          ViewLoading() => LinearProgressIndicator(semanticsLabel: ui.loading),
          ViewError(:final failure) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(failureMessage(context, failure)),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(_target, _target),
                ),
                onPressed: () => unawaited(controller.refresh()),
                child: Text(ui.retry),
              ),
            ],
          ),
          ViewData(:final value, :final staleness) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (staleness != null)
                StaleNotice(
                  staleness: staleness,
                  source: strings.bookSeries,
                  onRetry: () => unawaited(controller.refresh()),
                ),
              _Strip(
                strip: value,
                book: book,
                sources: sources,
                canSearch: !isStale && staleness == null,
              ),
            ],
          ),
        },
      ],
    );
  }
}

class _Strip extends StatelessWidget {
  const _Strip({
    required this.strip,
    required this.book,
    required this.sources,
    required this.canSearch,
  });

  final SeriesStrip strip;

  final Book book;

  final ReadarrSources sources;

  final bool canSearch;

  bool _searchable(SeriesStripEntry entry) =>
      canSearch &&
      !entry.current &&
      entry.state == ItemState.missing &&
      entry.book != null &&
      (entry.book!.parent ?? book.parent) != null &&
      sources.commands.supports(
        CommandAction.search,
        MediaTarget(entry.book!.ref),
      );

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final theme = Theme.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final tileWidth = _tileWidth * scale.clamp(1.0, 2.0);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    if (!strip.listed) {
      return Text(strings.bookSeriesUnlisted, style: quiet);
    }
    final hidden = strip.total - strip.entries.length;
    final entries = [
      for (final entry in strip.entries)
        entry.current ? entry.shownAs(book) : entry,
    ];
    final looks = [
      for (final entry in entries) _Look.of(context, entry, book.state),
    ];
    final searchHeight = entries.any(_searchable)
        ? _searchButtonHeight(context, strings.bookSeriesSearch, tileWidth)
        : 0.0;
    final height =
        looks.fold<double>(
          0,
          (tallest, look) => max(tallest, look.height(context, tileWidth)),
        ) +
        searchHeight;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(strip.title, style: theme.textTheme.titleMedium),
              Text(
                strings.bookSeriesPlace(strip.currentNumber, strip.total),
                style: quiet,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          container: true,
          label: strings.bookSeriesStripLabel(strip.title),
          child: SizedBox(
            height: height,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: entries.length,
              separatorBuilder: (context, index) => const SizedBox(width: _gap),
              itemBuilder: (context, index) {
                final entry = entries[index];
                final opens = !entry.current;
                return _Tile(
                  entry: entry,
                  look: looks[index],
                  width: tileWidth,
                  artwork: sources.artwork,
                  search: _searchable(entry)
                      ? _TileSearch(
                          key: ValueKey('series-search-${entry.bookId}'),
                          sources: sources,
                          book: entry.book!,
                          author: (entry.book!.parent ?? book.parent)!,
                          authorName:
                              entry.book!.parentTitle ?? book.parentTitle ?? '',
                        )
                      : null,
                  onOpen: opens
                      ? () => unawaited(
                          GoRouter.of(context).push<void>(
                            itemRoute(sources.book(entry.bookId)).location,
                          ),
                        )
                      : null,
                );
              },
            ),
          ),
        ),
        if (strip.statesOld)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(strings.bookSeriesStatesOld, style: quiet),
          ),
        if (hidden > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(strings.bookSeriesMore(hidden), style: quiet),
          ),
      ],
    );
  }
}

class _Look {
  const _Look({
    required this.entry,
    required this.tone,
    required this.icon,
    required this.word,
    required this.spoken,
    required this.title,
    required this.quiet,
    required this.place,
    required this.thisBook,
  });

  factory _Look.of(
    BuildContext context,
    SeriesStripEntry entry,
    ItemState currentState,
  ) {
    final strings = ReadarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = ItemStateColors.ofContext(context);
    final ItemState? state = entry.current ? currentState : entry.state;
    final (tone, icon, word) = switch (state) {
      final state? => (colors.of(state), state.stateIcon, state.stateLabel(ui)),
      null when entry.book == null && !entry.current => (
        null,
        Icons.help_outline,
        strings.bookSeriesStateUnknown,
      ),
      null => (null, Icons.menu_book_outlined, strings.bookSeriesInLibrary),
    };
    final place = strings.bookSeriesBook(entry.label);
    return _Look(
      entry: entry,
      tone: tone,
      icon: icon,
      word: word,
      spoken: [
        place,
        ?entry.book?.title,
        word,
        if (entry.current) strings.bookSeriesThisBook,
      ].join(', '),
      title: theme.textTheme.bodyMedium!,
      quiet: theme.textTheme.bodySmall!.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
      place: place,
      thisBook: strings.bookSeriesThisBook,
    );
  }

  final SeriesStripEntry entry;

  final StateTone? tone;

  final IconData icon;

  final String word;

  final String spoken;

  final TextStyle title;

  final TextStyle quiet;

  final String place;

  final String thisBook;

  static double _text(
    BuildContext context,
    String text,
    TextStyle style,
    double width, {
    int? maxLines,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: maxLines,
    )..layout(maxWidth: max(width, 1));
    final height = painter.height;
    painter.dispose();
    return height;
  }

  double height(BuildContext context, double tileWidth) {
    final inner = tileWidth - 2 * _pad;
    final icon = MediaQuery.textScalerOf(context).scale(16);
    final heading = entry.book?.title;
    final chipText = tone == null
        ? _text(context, word, quiet, inner - icon - 4)
        : _text(context, word, title, inner - 2 * _chipPad - icon - 4) +
              2 * _chipVertical;
    final parts = [
      _coverWidth * 1.5,
      _text(context, place, quiet, inner),
      if (heading != null) _text(context, heading, title, inner, maxLines: 2),
      chipText,
      if (entry.current) _text(context, thisBook, title, inner),
    ];
    return parts.fold<double>(0, (sum, part) => sum + part) +
        (parts.length - 1) * _spacing +
        2 * _pad +
        _slack;
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.entry,
    required this.look,
    required this.width,
    required this.artwork,
    required this.search,
    required this.onOpen,
  });

  final SeriesStripEntry entry;

  final _Look look;

  final double width;

  final ArtworkLoader artwork;

  final Widget? search;

  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final theme = Theme.of(context);
    final tone = look.tone;
    final heading = entry.book?.title;
    final chip = tone == null
        ? Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                look.icon,
                size: MediaQuery.textScalerOf(context).scale(16),
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Flexible(child: Text(look.word, style: look.quiet)),
            ],
          )
        : StateChip(tone: tone, icon: look.icon, text: look.word);
    final body = Padding(
      padding: const EdgeInsets.all(_pad),
      child: DefaultTextStyle(
        style: look.title,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: _spacing,
          children: [
            SizedBox(
              width: _coverWidth,
              height: _coverWidth * 1.5,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: ArtworkPoster(
                  kind: MediaKind.book,
                  images: entry.book?.images ?? const [],
                  artwork: artwork,
                  width: _coverWidth,
                  title: '${entry.number}',
                  initials: true,
                ),
              ),
            ),
            Text(look.place, style: look.quiet),
            if (heading != null)
              Text(heading, maxLines: 2, overflow: TextOverflow.ellipsis),
            chip,
            if (entry.current) Text(look.thisBook),
          ],
        ),
      ),
    );
    final framed = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: entry.current
              ? theme.colorScheme.primary
              : theme.colorScheme.outlineVariant,
          width: entry.current ? 2 : 1,
        ),
      ),
      child: body,
    );
    return SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: onOpen != null,
            label: look.spoken,
            hint: onOpen == null ? null : strings.bookSeriesOpenHint,
            excludeSemantics: true,
            onTap: onOpen,
            child: onOpen == null
                ? framed
                : InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: onOpen,
                    child: framed,
                  ),
          ),
          ?search,
        ],
      ),
    );
  }
}

double _searchButtonHeight(BuildContext context, String label, double width) {
  final painter = TextPainter(
    text: TextSpan(text: label, style: Theme.of(context).textTheme.labelLarge),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout(maxWidth: max(width - 24, 1));
  final height = painter.height;
  painter.dispose();
  return max(_target, height + 16);
}

class _TileSearch extends ConsumerWidget {
  const _TileSearch({
    required this.sources,
    required this.book,
    required this.author,
    required this.authorName,
    super.key,
  });

  final ReadarrSources sources;

  final Book book;

  final ItemRef author;

  final String authorName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ReadarrLocalizations.of(context);
    final searching = ref.watch(
      bookRowProvider((sources, book.ref, author))
          .select((state) => state.searching),
    );
    void search() =>
        unawaited(searchBook(context, ref, sources, book, author, authorName));
    return Semantics(
      button: true,
      excludeSemantics: true,
      enabled: !searching,
      label: strings.bookSearchTooltip(book.title),
      onTap: searching ? null : search,
      child: TextButton(
        style: TextButton.styleFrom(minimumSize: const Size(_target, _target)),
        onPressed: searching ? null : search,
        child: Text(strings.bookSeriesSearch),
      ),
    );
  }
}
