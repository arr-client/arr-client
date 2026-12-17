library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import '../models/library_record.dart';
import 'readarr_sources.dart';

enum BookFilter { all, missing, monitored, unmonitored }

bool bookIsMissing(Book book, {required DateTime now}) {
  if (!book.monitored) return false;
  if (book.hasFile) return false;
  return bookIsReleased(book.releaseDate, bookCount: book.bookCount, now: now);
}

bool bookMatches(BookFilter filter, Book book, {required DateTime now}) =>
    switch (filter) {
      BookFilter.all => true,
      BookFilter.missing => bookIsMissing(book, now: now),
      BookFilter.monitored => book.monitored,
      BookFilter.unmonitored => !book.monitored,
    };

Map<BookFilter, int> bookFilterCounts(
  List<Book> books, {
  required DateTime now,
}) => {
  for (final filter in BookFilter.values)
    filter: books.where((book) => bookMatches(filter, book, now: now)).length,
};

final bookFilterProvider =
    NotifierProvider.family<
      BookFilterController,
      BookFilter,
      (ReadarrSources, ItemRef)
    >(BookFilterController.new);

class BookFilterController extends Notifier<BookFilter> {
  BookFilterController(this.key);

  final (ReadarrSources, ItemRef) key;

  @override
  BookFilter build() => BookFilter.all;

  void choose(BookFilter filter) => state = filter;
}

String bookFilterName(ReadarrLocalizations strings, BookFilter filter) =>
    switch (filter) {
      BookFilter.all => strings.bookFilterAll,
      BookFilter.missing => strings.bookFilterMissing,
      BookFilter.monitored => strings.bookFilterMonitored,
      BookFilter.unmonitored => strings.bookFilterUnmonitored,
    };

String bookFilterEmpty(ReadarrLocalizations strings, BookFilter filter) =>
    switch (filter) {
      BookFilter.all => strings.noBooks,
      BookFilter.missing => strings.bookFilterNoneMissing,
      BookFilter.monitored => strings.bookFilterNoneMonitored,
      BookFilter.unmonitored => strings.bookFilterNoneUnmonitored,
    };

class BookFilterBar extends StatelessWidget {
  const BookFilterBar({
    required this.selected,
    required this.counts,
    required this.shown,
    required this.total,
    required this.isStale,
    required this.onChoose,
    super.key,
  });

  final BookFilter selected;

  final Map<BookFilter, int> counts;

  final int shown;

  final int total;

  final bool isStale;

  final ValueChanged<BookFilter> onChoose;

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final theme = Theme.of(context);
    final tone = ItemStateColors.ofContext(context).missing;
    final base = ChipTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            container: true,
            label: strings.bookFilterGroup,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final filter in BookFilter.values)
                  _chip(
                    context,
                    strings,
                    filter,
                    filter == BookFilter.missing
                        ? base.copyWith(
                            backgroundColor: tone.container,
                            selectedColor: tone.container,
                            side: BorderSide(
                              color: tone.accent,
                              width: selected == filter ? 2.5 : 1,
                            ),
                            labelStyle: theme.textTheme.labelLarge?.copyWith(
                              color: tone.onContainer,
                              fontWeight: selected == filter
                                  ? FontWeight.bold
                                  : null,
                            ),
                          )
                        : base,
                    tone,
                  ),
              ],
            ),
          ),
          if (selected != BookFilter.all)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  isStale
                      ? strings.bookFilterCountStale(shown, total)
                      : strings.bookFilterCount(shown, total),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    ReadarrLocalizations strings,
    BookFilter filter,
    ChipThemeData theme,
    StateTone tone,
  ) {
    final count = counts[filter] ?? 0;
    final name = bookFilterName(strings, filter);
    return ChipTheme(
      data: theme,
      child: WrappingChip.filter(
        key: ValueKey('book-filter-${filter.name}'),
        label: strings.bookFilterChip(name, count),
        semanticsLabel: strings.bookFilterSpoken(name, count),
        selected: selected == filter,
        avatar: filter == BookFilter.missing
            ? Icon(ItemState.missing.stateIcon, color: tone.accent)
            : null,
        onSelected: (_) => onChoose(filter),
      ),
    );
  }
}

class BookFilterEmpty extends StatelessWidget {
  const BookFilterEmpty({
    required this.filter,
    required this.isStale,
    required this.onShowAll,
    super.key,
  });

  final BookFilter filter;

  final bool isStale;

  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              isStale
                  ? strings.bookFilterNoneStale(bookFilterName(strings, filter))
                  : bookFilterEmpty(strings, filter),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: onShowAll,
            child: Text(strings.bookFilterShowAll),
          ),
        ],
      ),
    );
  }
}
