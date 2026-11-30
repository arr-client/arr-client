import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import '../readarr_routes.dart';
import 'detail_parts.dart';
import 'readarr_actions.dart';
import 'readarr_controllers.dart';
import 'readarr_sources.dart';

/// An author: who it is, the books, and what happened to them.
class AuthorScreen extends ConsumerWidget {
  /// Creates an [AuthorScreen] of the author [authorId].
  const AuthorScreen({
    required this.sources,
    required this.authorId,
    super.key,
  });

  /// The instance's.
  final ReadarrSources sources;

  /// The author.
  final int authorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = sources.author(authorId);
    final key = (sources, item);
    final state = ref.watch(authorProvider(key));
    final books = ref.watch(booksProvider(key));
    // The books come from a read of their own: where that is out of date, the
    // screen says so, with why.
    final shown = switch ((state, books)) {
      (
        ViewData(:final value, staleness: final own),
        ViewData(staleness: final ofBooks?),
      )
          when own == null || own.failure == null && ofBooks.failure != null =>
        ViewData(value, staleness: ofBooks),
      _ => state,
    };
    Future<void> refresh() async {
      ref
        ..invalidate(historyProvider(key))
        ..invalidate(optionsProvider(sources));
      await Future.wait([
        ref.read(authorProvider(key).notifier).refresh(),
        ref.read(booksProvider(key).notifier).refresh(),
      ]);
    }

    return ReadarrActionsScope(
      sources: sources,
      target: MediaTarget(item),
      child: DetailPage(
        title: switch (state) {
          ViewData(:final value) => value.title,
          ViewLoading() || ViewError() => '',
        },
        onRefresh: refresh,
        // Not for an author that is not there.
        menu: switch (shown) {
          ViewData(:final staleness) when staleness?.failure is! NotFound =>
            ReadarrMenu(
              sources: sources,
              item: item,
              isStale: staleness != null,
            ),
          _ => null,
        },
        body: StateScaffold<Author>(
          state: shown,
          itemId: item,
          onRetry: () => unawaited(refresh()),
          builder: (context, author, {required isStale}) => _AuthorBody(
            sources: sources,
            author: author,
            books: books,
            isStale: isStale,
            onRetry: () => unawaited(refresh()),
          ),
        ),
      ),
    );
  }
}

class _AuthorBody extends ConsumerWidget {
  const _AuthorBody({
    required this.sources,
    required this.author,
    required this.books,
    required this.isStale,
    required this.onRetry,
  });

  final ReadarrSources sources;
  final Author author;
  final ViewState<List<Book>> books;
  final bool isStale;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ReadarrLocalizations.of(context);
    final key = (sources, author.ref);
    final options =
        ref.watch(optionsProvider(sources)).value ?? const <ServerOption>[];
    final history = ref.watch(historyProvider(key));
    final list = switch (books) {
      ViewData(:final value) => value,
      ViewLoading() || ViewError() => const <Book>[],
    };
    final titles = {for (final book in list) book.ref: book.title};
    final overview = author.overview;
    final facts = _facts(strings, options);

    return DetailScroll(
      slivers: [
        SliverList.list(
          children: [
            const SizedBox(height: 16),
            _Header(sources: sources, author: author),
            const SizedBox(height: 16),
            ReadarrActions(
              sources: sources,
              target: MediaTarget(author.ref),
              monitored: author.monitored,
              isStale: isStale,
            ),
            DetailSlot(DetailSlotName.downloadProgress, item: author.ref),
            if (overview != null && overview.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(overview),
            ],
            if (facts.isNotEmpty) ...[
              SectionTitle(strings.details),
              FactList(facts),
            ],
            SectionTitle(strings.books),
          ],
        ),
        _books(context, strings),
        SliverToBoxAdapter(
          child: HistorySection(
            history: history.value,
            isLoading: history.isLoading,
            onRetry: () => ref.invalidate(historyProvider(key)),
            onShowAll: () =>
                unawaited(sources.navigator.openHistory(author.ref)),
            bookOf: (item) => titles[item],
          ),
        ),
      ],
    );
  }

  /// The books, latest first.
  Widget _books(BuildContext context, ReadarrLocalizations strings) {
    Widget part(List<Widget> children) => SliverList.list(children: children);

    switch (books) {
      case ViewLoading():
        return part([LinearProgressIndicator(semanticsLabel: strings.books)]);
      case ViewError(:final failure):
        return part([
          Text(failureMessage(context, failure)),
          TextButton(onPressed: onRetry, child: Text(strings.retryBooks)),
        ]);
      case ViewData(:final value) when value.isEmpty:
        return part([Text(strings.noBooks)]);
      case ViewData(:final value):
        final sorted = [...value]..sort(_latestFirst);
        // Built as it scrolls into view: an author may have hundreds.
        return SliverList.builder(
          itemCount: sorted.length,
          itemBuilder: (context, index) =>
              _BookRow(sources: sources, book: sorted[index]),
        );
    }
  }

  // Without a year the server does not know when it came out: those are last.
  static int _latestFirst(Book a, Book b) {
    final byYear = (b.year ?? 0).compareTo(a.year ?? 0);
    return byYear != 0 ? byYear : a.sortTitle.compareTo(b.sortTitle);
  }

  /// What the server gives; the rest is left out.
  List<(String, String)> _facts(
    ReadarrLocalizations strings,
    List<ServerOption> options,
  ) {
    String? option(ServerOptionKind kind, int? id) => options
        .where((option) => option.kind == kind && option.id == id)
        .firstOrNull
        ?.label;
    final quality = option(
      ServerOptionKind.qualityProfile,
      author.qualityProfileId,
    );
    final metadata = option(
      ServerOptionKind.metadataProfile,
      author.metadataProfileId,
    );
    final tags = [
      for (final id in author.tagIds) ?option(ServerOptionKind.tag, id),
    ]..sort();

    return [
      if (quality != null) (strings.qualityProfile, quality),
      if (metadata != null) (strings.metadataProfile, metadata),
      if (tags.isNotEmpty) (strings.tags, tags.join(strings.listSeparator)),
      if (author.path case final path?) (strings.path, path),
    ];
  }
}

/// The picture, name and where the author stands. Monitoring is shown by its
/// switch.
class _Header extends StatelessWidget {
  const _Header({required this.sources, required this.author});

  final ReadarrSources sources;
  final Author author;

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final theme = Theme.of(context);
    return CoverBeside(
      cover: Artwork(
        images: author.images,
        types: const [MediaImageType.poster, MediaImageType.cover],
        loader: sources.artwork,
        width: coverWidth,
        aspectRatio: 2 / 3,
        placeholder: Icons.person_outline,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(author.title, style: theme.textTheme.headlineSmall),
          ),
          const SizedBox(height: 8),
          ItemStateLine(author.state),
          if (author.sizeOnDisk > 0) ...[
            const SizedBox(height: 4),
            Text(strings.sizeOnDisk(formatBytes(context, author.sizeOnDisk))),
          ],
        ],
      ),
    );
  }
}

class _BookRow extends StatelessWidget {
  const _BookRow({required this.sources, required this.book});

  final ReadarrSources sources;
  final Book book;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Artwork(
      images: book.images,
      types: const [MediaImageType.cover],
      loader: sources.artwork,
      width: 40,
      aspectRatio: 2 / 3,
      placeholder: Icons.menu_book_outlined,
    ),
    title: Text(book.title),
    subtitle: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // As the server writes it, with the place in the series.
        if (book.seriesTitle case final series?) Text(series),
        // A year is a name, not a quantity: no grouping.
        if (book.year case final year?) Text('$year'),
        ItemStateLine(book.state),
        if (!book.monitored && book.state != ItemState.unmonitored)
          const MonitoredLine(monitored: false),
      ],
    ),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => unawaited(context.push<void>(itemRoute(book.ref).location)),
  );
}
