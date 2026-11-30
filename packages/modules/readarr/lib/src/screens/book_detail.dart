import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import '../readarr_routes.dart';
import 'detail_parts.dart';
import 'labels.dart';
import 'readarr_actions.dart';
import 'readarr_actions_controller.dart';
import 'readarr_controllers.dart';
import 'readarr_sources.dart';

/// A book, its files and editions, and what happened to it.
class BookScreen extends ConsumerWidget {
  /// Creates a [BookScreen] of the book [bookId].
  const BookScreen({required this.sources, required this.bookId, super.key});

  /// The instance's.
  final ReadarrSources sources;

  /// The book.
  final int bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = sources.book(bookId);
    final key = (sources, item);
    final state = ref.watch(bookProvider(key));
    final files = ref.watch(filesProvider(key));
    // The files come from a read of their own: where that is out of date, the
    // screen says so, with why.
    final shown = switch ((state, files)) {
      (
        ViewData(:final value, staleness: final own),
        ViewData(staleness: final ofFiles?),
      )
          when own == null || own.failure == null && ofFiles.failure != null =>
        ViewData(value, staleness: ofFiles),
      _ => state,
    };

    Future<void> refresh() async {
      ref.invalidate(historyProvider(key));
      await Future.wait([
        ref.read(bookProvider(key).notifier).refresh(),
        ref.read(filesProvider(key).notifier).refresh(),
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
        // Not for a book that is not there.
        menu: switch (shown) {
          ViewData(:final staleness) when staleness?.failure is! NotFound =>
            ReadarrMenu(
              sources: sources,
              item: item,
              isStale: staleness != null,
            ),
          _ => null,
        },
        body: StateScaffold<Book>(
          state: shown,
          itemId: item,
          onRetry: () => unawaited(refresh()),
          builder: (context, book, {required isStale}) => _BookBody(
            sources: sources,
            book: book,
            files: files,
            isStale: isStale,
            onRetry: () => unawaited(refresh()),
          ),
        ),
      ),
    );
  }
}

class _BookBody extends ConsumerWidget {
  const _BookBody({
    required this.sources,
    required this.book,
    required this.files,
    required this.isStale,
    required this.onRetry,
  });

  final ReadarrSources sources;
  final Book book;
  final ViewState<List<MediaFile>> files;
  final bool isStale;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ReadarrLocalizations.of(context);
    final key = (sources, book.ref);
    final history = ref.watch(historyProvider(key));
    final author = book.parent;
    final overview = book.overview;
    final target = MediaTarget(book.ref);
    final deleting = ref.watch(
      readarrActionsProvider((sources, target))
          .select((state) => state.deletingFile),
    );
    // The screen's own context, which outlives the rows of the list.
    final screen = context;

    return DetailScroll(
      slivers: [
        SliverList.list(
          children: [
            const SizedBox(height: 16),
            if (author != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.person_outline),
                title: Text(book.parentTitle ?? strings.openAuthor),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    unawaited(context.push<void>(itemRoute(author).location)),
              ),
            _Header(sources: sources, book: book),
            const SizedBox(height: 16),
            ReadarrActions(
              sources: sources,
              target: target,
              monitored: book.monitored,
              isStale: isStale,
            ),
            DetailSlot(
              DetailSlotName.downloadProgress,
              item: book.ref,
              parent: author,
            ),
            if (overview != null && overview.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(overview),
            ],
            SectionTitle(strings.files),
          ],
        ),
        _files(
          context,
          strings,
          // Only a file the instance has just listed can be deleted.
          onDelete: isStale || deleting
              ? null
              : (file) =>
                    unawaited(deleteBookFile(screen, ref, sources, book, file)),
        ),
        SliverToBoxAdapter(
          child: HistorySection(
            history: history.value,
            isLoading: history.isLoading,
            onRetry: () => ref.invalidate(historyProvider(key)),
            onShowAll: () => unawaited(sources.navigator.openHistory(book.ref)),
          ),
        ),
        // Last: a well known book has very many.
        ..._editions(strings),
      ],
    );
  }

  /// The files by path, which keeps the parts of an audiobook together.
  Widget _files(
    BuildContext context,
    ReadarrLocalizations strings, {
    required void Function(MediaFile file)? onDelete,
  }) {
    Widget part(List<Widget> children) => SliverList.list(children: children);

    switch (files) {
      case ViewLoading():
        return part([LinearProgressIndicator(semanticsLabel: strings.files)]);
      case ViewError(:final failure):
        return part([
          Text(failureMessage(context, failure)),
          TextButton(onPressed: onRetry, child: Text(strings.retryFiles)),
        ]);
      case ViewData(:final value) when value.isEmpty:
        return part([Text(strings.noFiles)]);
      case ViewData(:final value):
        final sorted = [...value]..sort((a, b) => a.path.compareTo(b.path));
        // Built as it scrolls into view: an audiobook may have hundreds.
        return SliverList.builder(
          itemCount: sorted.length,
          itemBuilder: (context, index) =>
              _FileRow(file: sorted[index], onDelete: onDelete),
        );
    }
  }

  /// The monitored edition first. A book saved from a list has no editions:
  /// nothing is said of them until the book has been read.
  List<Widget> _editions(ReadarrLocalizations strings) {
    if (book.editions.isEmpty && isStale) return const [];
    final sorted = [
      ...book.editions.where((edition) => edition.monitored),
      ...book.editions.where((edition) => !edition.monitored),
    ];
    return [
      SliverList.list(
        children: [
          SectionTitle(strings.editions),
          if (sorted.isEmpty) Text(strings.noEditions),
        ],
      ),
      SliverList.builder(
        itemCount: sorted.length,
        itemBuilder: (context, index) => _EditionRow(sorted[index]),
      ),
    ];
  }
}

/// The cover, title, series and where the book stands. Monitoring is shown by
/// its switch.
class _Header extends StatelessWidget {
  const _Header({required this.sources, required this.book});

  final ReadarrSources sources;
  final Book book;

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final theme = Theme.of(context);
    return CoverBeside(
      cover: Artwork(
        images: book.images,
        types: const [MediaImageType.cover],
        loader: sources.artwork,
        width: coverWidth,
        aspectRatio: 2 / 3,
        placeholder: Icons.menu_book_outlined,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(book.title, style: theme.textTheme.headlineSmall),
          ),
          if (book.seriesTitle case final series?) Text(series),
          if (book.year case final year?) Text('$year'),
          const SizedBox(height: 8),
          ItemStateLine(book.state),
          if (book.sizeOnDisk > 0) ...[
            const SizedBox(height: 4),
            Text(strings.sizeOnDisk(formatBytes(context, book.sizeOnDisk))),
          ],
        ],
      ),
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({required this.file, required this.onDelete});

  final MediaFile file;

  /// Null while files cannot be deleted.
  final void Function(MediaFile file)? onDelete;

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final delete = onDelete;
    final facts = [
      ?file.quality?.name,
      ?file.audio,
      if (file.size > 0) formatBytes(context, file.size),
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(file.path),
      subtitle: facts.isEmpty ? null : Text(facts.join(strings.separator)),
      trailing: IconButton(
        icon: const Icon(Icons.delete_outline),
        color: Theme.of(context).colorScheme.error,
        tooltip: strings.deleteFileOf(fileName(file.path)),
        onPressed: delete == null ? null : () => delete(file),
      ),
    );
  }
}

class _EditionRow extends StatelessWidget {
  const _EditionRow(this.edition);

  final Edition edition;

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final date = edition.releaseDate;
    final facts = [
      ?edition.format,
      if (edition.pageCount case final count?) strings.pages(count),
      // A day of the calendar, which no time zone may move.
      if (date != null)
        formatDay(context, DateTime(date.year, date.month, date.day)),
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        edition.title.isEmpty ? strings.untitledEdition : edition.title,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (facts.isNotEmpty) Text(facts.join(strings.separator)),
          if (edition.isbn case final isbn?) Text(strings.isbn(isbn)),
          if (edition.monitored) Text(strings.monitoredEdition),
        ],
      ),
    );
  }
}
