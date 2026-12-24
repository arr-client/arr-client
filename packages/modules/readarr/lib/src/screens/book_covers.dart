library;

import 'dart:async';
import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import '../readarr_routes.dart';
import 'book_row.dart';
import 'book_row_controller.dart';
import 'readarr_sources.dart';

const bookCoverMinWidth = 130.0;

const bookCoverGap = 12.0;

const bookCoverRatio = 2 / 3;

const _menuSize = 48.0;

const _captionPad = 8.0;

const _captionGap = 4.0;

int bookCoverColumns(double width, double textScale) {
  final least = bookCoverMinWidth * math.max(1.0, textScale);
  return math.max(1, ((width + bookCoverGap) / (least + bookCoverGap)).floor());
}

String bookCoverYear(BuildContext context, Book book) {
  final released = book.releaseDate;
  if (released == null) return '';
  return NumberFormat(
    '0',
    Localizations.localeOf(context).toString(),
  ).format(released.year);
}

typedef BookCoverEntry = (Book book, String? position);

String _detail(
  BuildContext context,
  ReadarrLocalizations strings,
  BookCoverEntry entry,
) => [
  if (entry.$2 case final position?) strings.seriesPosition(position),
  bookCoverYear(context, entry.$1),
].where((part) => part.isNotEmpty).join(strings.listSeparator);

const _wordBelowFrom = 1.3;

const _titleLinesLarge = 3;

const _titleLines = 2;

const _largeText = 2.0;

bool bookWordBelow(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) / 14 >= _wordBelowFrom;

int bookTitleLines(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) / 14 >= _largeText
    ? _titleLinesLarge
    : _titleLines;

double _textHeight(
  String text,
  TextStyle style,
  TextScaler scaler,
  TextDirection direction,
  double width, {
  int? maxLines,
}) {
  if (text.isEmpty) return 0;
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: direction,
    textScaler: scaler,
    maxLines: maxLines,
  )..layout(maxWidth: math.max(1, width));
  final height = painter.height;
  painter.dispose();
  return height;
}

double bookCaptionHeight(
  BuildContext context,
  List<BookCoverEntry> entries,
  double tileWidth,
) {
  final strings = ReadarrLocalizations.of(context);
  final ui = UiLocalizations.of(context);
  final theme = Theme.of(context).textTheme;
  final scaler = MediaQuery.textScalerOf(context);
  final direction = Directionality.of(context);
  final chipStyle = DefaultTextStyle.of(context).style.merge(theme.bodyMedium);
  final icon = scaler.scale(16);
  var title = 0.0;
  var detail = 0.0;
  for (final entry in entries) {
    title = math.max(
      title,
      _textHeight(
        entry.$1.title,
        theme.bodyMedium!,
        scaler,
        direction,
        tileWidth,
        maxLines: bookTitleLines(context),
      ),
    );
    detail = math.max(
      detail,
      _textHeight(
        _detail(context, strings, entry),
        theme.bodySmall!,
        scaler,
        direction,
        tileWidth,
      ),
    );
  }
  var chip = 0.0;
  for (final state in {
    if (bookWordBelow(context))
      for (final entry in entries) entry.$1.state,
  }) {
    chip = math.max(
      chip,
      math.max(
            icon,
            _textHeight(
              state.stateLabel(ui),
              chipStyle,
              scaler,
              direction,
              tileWidth - 12 - icon - 4,
            ),
          ) +
          4,
    );
  }
  return _captionPad +
      title +
      (detail > 0 ? _captionGap + detail : 0) +
      (chip > 0 ? _captionGap + chip : 0);
}

class BookCoverGrid extends StatefulWidget {
  const BookCoverGrid({
    required this.sources,
    required this.entries,
    required this.author,
    required this.authorName,
    required this.isStale,
    super.key,
  });

  final ReadarrSources sources;

  final List<BookCoverEntry> entries;

  final ItemRef author;

  final String authorName;

  final bool isStale;

  @override
  State<BookCoverGrid> createState() => _BookCoverGridState();
}

class _BookCoverGridState extends State<BookCoverGrid> {
  Object? _basis;
  double _caption = 0;

  double _captionFor(BuildContext context, double tileWidth) {
    final strings = ReadarrLocalizations.of(context);
    final basis = Object.hash(
      tileWidth,
      MediaQuery.textScalerOf(context),
      Theme.of(context).textTheme,
      Localizations.localeOf(context),
      Object.hashAll([
        for (final entry in widget.entries)
          Object.hash(
            entry.$1.title,
            entry.$1.state,
            _detail(context, strings, entry),
          ),
      ]),
    );
    if (basis != _basis) {
      _basis = basis;
      _caption = bookCaptionHeight(context, widget.entries, tileWidth);
    }
    return _caption;
  }

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.crossAxisExtent;
      final columns = bookCoverColumns(
        width,
        MediaQuery.textScalerOf(context).scale(1),
      );
      final tileWidth = (width - bookCoverGap * (columns - 1)) / columns;
      final caption = _captionFor(context, tileWidth);
      return SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: bookCoverGap,
          crossAxisSpacing: bookCoverGap,
          mainAxisExtent: tileWidth / bookCoverRatio + caption,
        ),
        itemCount: widget.entries.length,
        itemBuilder: (context, index) {
          final (book, position) = widget.entries[index];
          return BookCoverTile(
            sources: widget.sources,
            book: book,
            position: position,
            author: widget.author,
            authorName: widget.authorName,
            isStale: widget.isStale,
            width: tileWidth,
          );
        },
      );
    },
  );
}

enum _CoverAction { monitor, search }

class BookCoverChip extends StatelessWidget {
  const BookCoverChip({
    required this.state,
    required this.word,
    required this.width,
    required this.withWord,
    super.key,
  });

  final ItemState state;

  final String word;

  final double width;

  final bool withWord;

  static const widthShare = 0.6;

  @override
  Widget build(BuildContext context) {
    const cinema = CinemaColors.dark;
    final tone = ItemStateColors.dark.of(state);
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: cinema.text, letterSpacing: 0);
    return Tooltip(
      message: word,
      excludeFromSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width * widthShare),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: cinema.scrim,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(state.stateIcon, size: 14, color: tone.accent),
                  if (withWord) ...[
                    const SizedBox(width: 4),
                    Text(
                      word,
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: style,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class BookCoverTile extends ConsumerStatefulWidget {
  const BookCoverTile({
    required this.sources,
    required this.book,
    required this.author,
    required this.authorName,
    required this.isStale,
    required this.width,
    this.position,
    super.key,
  });

  final ReadarrSources sources;

  final Book book;

  final String? position;

  final ItemRef author;

  final String authorName;

  final bool isStale;

  final double width;

  @override
  ConsumerState<BookCoverTile> createState() => _BookCoverTileState();
}

class _BookCoverTileState extends ConsumerState<BookCoverTile> {
  final _menuKey = GlobalKey<PopupMenuButtonState<_CoverAction>>();

  ReadarrSources get sources => widget.sources;
  Book get book => widget.book;
  String? get position => widget.position;
  ItemRef get author => widget.author;
  String get authorName => widget.authorName;
  bool get isStale => widget.isStale;
  double get width => widget.width;

  void _showMenu() {
    if (!isStale) _menuKey.currentState?.showButtonMenu();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(bookRowProvider((sources, book.ref, author)));
    final monitored = state.monitored ?? book.monitored;
    final detail = _detail(context, strings, (book, position));
    final year = bookCoverYear(context, book);
    final canSearch = sources.commands.supports(
      CommandAction.search,
      MediaTarget(book.ref),
    );
    void open() => unawaited(context.push<void>(itemRoute(book.ref).location));
    final stateWord = book.state.stateLabel(ui);
    final base = year.isEmpty
        ? strings.bookCoverLabelNoYear(book.title, authorName, stateWord)
        : strings.bookCoverLabel(book.title, authorName, year, stateWord);
    final label = [
      base,
      if (position case final place?) strings.seriesPosition(place),
    ].join(strings.listSeparator);
    final wordBelow = bookWordBelow(context);
    return Stack(
      children: [
        Positioned.fill(
          child: Semantics(
            button: true,
            label: label,
            onTap: open,
            onLongPress: isStale ? null : _showMenu,
            excludeSemantics: true,
            child: InkWell(
              key: ValueKey('book-cover-${book.ref.remoteId}'),
              borderRadius: BorderRadius.circular(8),
              onTap: open,
              onLongPress: isStale ? null : _showMenu,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: width,
                    height: width / bookCoverRatio,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ArtworkPoster(
                            kind: MediaKind.book,
                            images: book.images,
                            artwork: sources.artwork,
                            width: width,
                            title: book.title,
                          ),
                          PositionedDirectional(
                            start: 4,
                            bottom: 4,
                            child: BookCoverChip(
                              state: book.state,
                              word: stateWord,
                              width: width,
                              withWord: !wordBelow,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: _captionPad),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          book.title,
                          maxLines: bookTitleLines(context),
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                        if (detail.isNotEmpty) ...[
                          const SizedBox(height: _captionGap),
                          Text(
                            detail,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        if (wordBelow) ...[
                          const SizedBox(height: _captionGap),
                          ItemStateLine(book.state),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        PositionedDirectional(
          top: 0,
          end: 0,
          child: DecoratedBox(
            key: ValueKey('book-menu-${book.ref.remoteId}'),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface.withValues(alpha: 0.85),
              shape: BoxShape.circle,
            ),
            child: PopupMenuButton<_CoverAction>(
              key: _menuKey,
              tooltip: strings.bookCoverMenu(book.title),
              padding: const EdgeInsets.all((_menuSize - 24) / 2),
              enabled: !isStale,
              onSelected: (action) => unawaited(switch (action) {
                _CoverAction.monitor => setBookMonitored(
                  context,
                  ref,
                  sources,
                  book,
                  author,
                  monitored: !monitored,
                ),
                _CoverAction.search => searchBook(
                  context,
                  ref,
                  sources,
                  book,
                  author,
                  authorName,
                ),
              }),
              itemBuilder: (context) => [
                CheckedPopupMenuItem(
                  value: _CoverAction.monitor,
                  checked: monitored,
                  enabled: !state.saving,
                  child: Text(strings.bookMonitorSwitch(book.title)),
                ),
                if (canSearch)
                  PopupMenuItem(
                    value: _CoverAction.search,
                    enabled: !state.searching,
                    child: Text(strings.bookSearchTooltip(book.title)),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
