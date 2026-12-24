library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import '../models/series_record.dart';
import 'book_covers.dart';
import 'book_filter.dart';
import 'book_row.dart';
import 'books_layout.dart';
import 'detail_parts.dart';
import 'readarr_controllers.dart';
import 'readarr_sources.dart';

enum BookOrder { releaseDate, series }

final bookOrderProvider = NotifierProvider<BookOrderController, BookOrder>(
  BookOrderController.new,
);

class BookOrderController extends Notifier<BookOrder> {
  @override
  BookOrder build() => BookOrder.releaseDate;

  void choose(BookOrder order) => state = order;
}

class AuthorBooks extends ConsumerWidget {
  const AuthorBooks({
    required this.sources,
    required this.author,
    required this.books,
    required this.isStale,
    required this.onRetry,
    super.key,
  });

  final ReadarrSources sources;

  final Author author;

  final ViewState<List<Book>> books;

  final bool isStale;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ReadarrLocalizations.of(context);

    Widget part(List<Widget> children) =>
        SliverList.list(children: [SectionTitle(strings.books), ...children]);

    switch (books) {
      case ViewLoading():
        return part([LinearProgressIndicator(semanticsLabel: strings.books)]);
      case ViewError(:final failure):
        return part([
          QuietReadFailure(
            failure: failure,
            onRetry: onRetry,
            retryLabel: strings.retryBooks,
          ),
        ]);
      case ViewData(:final value) when value.isEmpty:
        return part([Text(strings.noBooks)]);
      case ViewData(:final value):
        final order = ref.watch(bookOrderProvider);
        final layout = ref.watch(booksLayoutProvider(sources));
        final filterKey = (sources, author.ref);
        final filter = ref.watch(bookFilterProvider(filterKey));
        final now = DateTime.now();
        final matching = [
          for (final book in value)
            if (bookMatches(filter, book, now: now)) book,
        ];
        void choose(BookFilter next) =>
            ref.read(bookFilterProvider(filterKey).notifier).choose(next);
        final choice = part([
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final each in BookOrder.values)
                WrappingChip.choice(
                  label: switch (each) {
                    BookOrder.releaseDate => strings.orderByReleaseDate,
                    BookOrder.series => strings.orderBySeries,
                  },
                  selected: order == each,
                  onSelected: (_) =>
                      ref.read(bookOrderProvider.notifier).choose(each),
                ),
              BooksLayoutToggle(sources: sources),
            ],
          ),
          const SizedBox(height: 12),
          BookFilterBar(
            selected: filter,
            counts: bookFilterCounts(value, now: now),
            shown: matching.length,
            total: value.length,
            isStale: isStale,
            onChoose: choose,
          ),
          if (matching.isEmpty)
            BookFilterEmpty(
              filter: filter,
              isStale: isStale,
              onShowAll: () => choose(BookFilter.all),
            ),
        ]);
        return SliverMainAxisGroup(
          slivers: [
            choice,
            ...switch (order) {
              BookOrder.releaseDate => [_rows(layout, _latestFirst(matching))],
              BookOrder.series => _grouped(
                context,
                ref,
                layout,
                value,
                matching,
              ),
            },
          ],
        );
    }
  }

  List<Widget> _grouped(
    BuildContext context,
    WidgetRef ref,
    CoversLayout layout,
    List<Book> books,
    List<Book> matching,
  ) {
    final strings = ReadarrLocalizations.of(context);
    final key = (sources, author.ref);
    final series = ref.watch(seriesProvider(key));
    Widget part(List<Widget> children) => SliverList.list(children: children);

    switch (series.value) {
      case Ok(:final value) when !series.isLoading || value.isNotEmpty:
        return _groups(strings, layout, value, books, matching);
      case Err(:final error) when !series.isLoading:
        return [
          part([
            QuietReadFailure(
              failure: error,
              heading: strings.seriesFailed,
              onRetry: () => ref.invalidate(seriesProvider(key)),
              retryLabel: strings.retrySeries,
            ),
            const SizedBox(height: 8),
          ]),
          _rows(layout, _latestFirst(matching)),
        ];
      case _:
        return [
          part([
            LinearProgressIndicator(semanticsLabel: strings.orderBySeries),
          ]),
        ];
    }
  }

  List<Widget> _groups(
    ReadarrLocalizations strings,
    CoversLayout layout,
    List<AuthorSeries> series,
    List<Book> books,
    List<Book> matching,
  ) {
    final byId = {for (final book in books) book.ref.remoteId: book};
    final shown = {for (final book in matching) book.ref.remoteId};
    final listed = <int>{};
    final groups = <Widget>[];
    var hasSeries = false;
    for (final each in series) {
      final all = [
        for (final entry in each.entries)
          if (byId[entry.bookId] case final book?) (book, entry.position),
      ];
      if (all.isEmpty) continue;
      hasSeries = true;
      listed.addAll([for (final (book, _) in all) book.ref.remoteId]);
      final entries = [
        for (final entry in all)
          if (shown.contains(entry.$1.ref.remoteId)) entry,
      ];
      if (entries.isEmpty) continue;
      groups
        ..add(
          SliverToBoxAdapter(
            child: _SeriesHeader(
              title: each.title,
              onDisk: all.where((entry) => entry.$1.hasFile).length,
              count: all.length,
            ),
          ),
        )
        ..add(switch (layout) {
          CoversLayout.list => SliverList.builder(
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final (book, position) = entries[index];
              return _row(book, position: position, group: each.id);
            },
          ),
          CoversLayout.covers => _covers(entries),
        });
    }
    final rest = [
      for (final book in matching)
        if (!listed.contains(book.ref.remoteId)) book,
    ];
    return [
      if (!hasSeries)
        SliverToBoxAdapter(child: Text(strings.noSeries))
      else ...[
        ...groups,
        if (rest.isNotEmpty)
          SliverToBoxAdapter(child: SectionTitle(strings.notInASeries)),
      ],
      _rows(layout, _latestFirst(rest)),
    ];
  }

  Widget _rows(CoversLayout layout, List<Book> sorted) => switch (layout) {
    CoversLayout.list => SliverList.builder(
      itemCount: sorted.length,
      itemBuilder: (context, index) => _row(sorted[index]),
    ),
    CoversLayout.covers => _covers([for (final book in sorted) (book, null)]),
  };

  Widget _covers(List<BookCoverEntry> entries) => BookCoverGrid(
    sources: sources,
    entries: entries,
    author: author.ref,
    authorName: author.title,
    isStale: isStale,
  );

  Widget _row(Book book, {String? position, int? group}) => BookRow(
    key: ValueKey('book-$group-${book.ref.remoteId}'),
    sources: sources,
    book: book,
    author: author.ref,
    authorName: author.title,
    position: position,
    isStale: isStale,
  );
}

List<Book> _latestFirst(List<Book> books) => [...books]
  ..sort((a, b) {
    final byDate = switch ((a.releaseDate, b.releaseDate)) {
      (final first?, final second?) => second.compareTo(first),
      (null, null) => 0,
      (null, _) => 1,
      (_, null) => -1,
    };
    return byDate != 0 ? byDate : a.sortTitle.compareTo(b.sortTitle);
  });

class _SeriesHeader extends StatelessWidget {
  const _SeriesHeader({
    required this.title,
    required this.onDisk,
    required this.count,
  });

  final String title;

  final int onDisk;

  final int count;

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final tone = (onDisk >= count ? ItemState.downloaded : ItemState.partial)
        .tone(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Text(strings.seriesOnDisk(onDisk, count)),
            const SizedBox(height: 4),
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: onDisk / count,
                color: tone.accent,
                backgroundColor: tone.container,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
