library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import '../readarr_routes.dart';
import 'book_covers.dart';
import 'book_series.dart';
import 'book_series_controller.dart';
import 'readarr_controllers.dart';
import 'readarr_sources.dart';

const moreByLimit = 12;

const moreByTitleLines = 8;

List<Book> moreByAuthor(
  List<Book> books,
  ItemRef current, {
  Set<int> inSeries = const {},
}) {
  final others = [
    for (final book in books)
      if (book.ref != current && !inSeries.contains(book.ref.remoteId)) book,
  ]..sort(_newestFirst);
  return others.take(moreByLimit).toList();
}

int _newestFirst(Book a, Book b) {
  final byDate = switch ((a.releaseDate, b.releaseDate)) {
    (final first?, final second?) => second.compareTo(first),
    (null, null) => 0,
    (null, _) => 1,
    (_, null) => -1,
  };
  return byDate != 0 ? byDate : a.sortTitle.compareTo(b.sortTitle);
}

class MoreByAuthor extends ConsumerWidget {
  const MoreByAuthor({required this.sources, required this.book, super.key});

  final ReadarrSources sources;

  final Book book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final author = book.parent;
    final seriesKey = bookSeriesKeyOf(sources, book);
    if (author == null || seriesKey == null) return const SizedBox.shrink();
    final series = ref.watch(bookSeriesProvider(seriesKey));
    final inSeries = switch (series) {
      ViewData(:final value) when value.listed => {
        for (final entry in value.entries) entry.bookId,
      },
      ViewLoading() when book.seriesTitle != null => null,
      _ => const <int>{},
    };
    if (inSeries == null) return const SizedBox.shrink();
    final view = ref.watch(booksProvider((sources, author)));
    final others = switch (view) {
      ViewData(:final value, :final staleness)
          when staleness?.failure == null =>
        moreByAuthor(value, book.ref, inSeries: inSeries),
      ViewData() || ViewLoading() || ViewError() => const <Book>[],
    };
    if (others.isEmpty) return const SizedBox.shrink();
    final strings = ReadarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final name = book.parentTitle;
    return Padding(
      padding: const EdgeInsets.only(top: SectionSpacing.betweenSections),
      child: PosterRail(
        key: const ValueKey('more-by-author'),
        title: name == null
            ? strings.moreByThisAuthor
            : strings.moreByAuthor(name),
        itemCount: others.length,
        titleLines: moreByTitleLines,
        withReason: true,
        onSeeAll: () => unawaited(
          GoRouter.of(context).push<void>(itemRoute(author).location),
        ),
        itemBuilder: (context, index, width) {
          final other = others[index];
          return PosterCard(
            key: ValueKey(('more-by-book', other.ref.remoteId)),
            kind: MediaKind.book,
            images: other.images,
            artwork: sources.artwork,
            title: other.title,
            width: width,
            reason: bookCoverYear(context, other),
            chip: PosterChip(
              icon: other.state.stateIcon,
              label: other.state.stateLabel(ui),
              color: ItemStateColors.dark.of(other.state).accent,
            ),
            index: index,
            count: others.length,
            onTap: () => unawaited(
              GoRouter.of(context).push<void>(itemRoute(other.ref).location),
            ),
          );
        },
      ),
    );
  }
}
