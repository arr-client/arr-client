import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import '../readarr_routes.dart';
import 'book_changes.dart';
import 'book_file_card.dart';
import 'book_series.dart';
import 'book_series_controller.dart';
import 'detail_parts.dart';
import 'labels.dart';
import 'page_facts.dart';
import 'readarr_actions.dart';
import 'readarr_actions_controller.dart';
import 'readarr_controllers.dart';
import 'readarr_sources.dart';

class BookScreen extends ConsumerWidget {
  const BookScreen({required this.sources, required this.bookId, super.key});

  final ReadarrSources sources;

  final int bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = sources.book(bookId);
    final key = (sources, item);
    final state = ref.watch(bookProvider(key));
    final files = ref.watch(filesProvider(key));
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
      ref
        ..invalidate(historyProvider(key))
        ..invalidate(renamingProvider(sources));
      final seriesKey = switch (state) {
        ViewData(:final value) => bookSeriesKeyOf(sources, value),
        _ => null,
      };
      await Future.wait([
        ref.read(bookProvider(key).notifier).refresh(),
        ref.read(filesProvider(key).notifier).refresh(),
        if (seriesKey != null)
          ref.read(bookSeriesProvider(seriesKey).notifier).refresh(),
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
        menu: switch (shown) {
          ViewData(:final staleness) when staleness?.failure is! NotFound =>
            ReadarrMenu(
              sources: sources,
              item: item,
              author: switch (state) {
                ViewData(:final value) => value.parent,
                ViewLoading() || ViewError() => null,
              },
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
    final busy = ref.watch(
      readarrActionsProvider((sources, target)).select((state) => state.busy),
    );
    final locked = isStale || busy;
    final screen = context;
    final facts = bookFacts(context, strings, book);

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
            BookUpgradeLine(
              sources: sources,
              book: book,
              files: files,
              isStale: isStale,
            ),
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
            if (facts.isNotEmpty) ...[
              SectionTitle(strings.details),
              FactList(facts),
            ],
            if (book.links.isNotEmpty) ...[
              SectionTitle(strings.linksTitle),
              ExternalLinks(book.links),
            ],
            BookSeriesSection(sources: sources, book: book),
            SectionTitle(strings.files),
          ],
        ),
        _files(
          context,
          strings,
          onDelete: locked
              ? null
              : (file) =>
                    unawaited(deleteBookFile(screen, ref, sources, book, file)),
          onQuality: locked
              ? null
              : (file) => unawaited(
                  changeFileQuality(screen, ref, sources, book, file),
                ),
        ),
        SliverToBoxAdapter(
          child: HistorySection(
            history: history.value,
            isLoading: history.isLoading,
            onRetry: () => ref.invalidate(historyProvider(key)),
            onShowAll: () => unawaited(sources.navigator.openHistory(book.ref)),
          ),
        ),
        ..._editions(
          strings,
          onChange: locked
              ? null
              : () => unawaited(changeBookEdition(screen, ref, sources, book)),
        ),
      ],
    );
  }

  Widget _files(
    BuildContext context,
    ReadarrLocalizations strings, {
    required void Function(MediaFile file)? onDelete,
    required void Function(MediaFile file)? onQuality,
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
        return SliverList.builder(
          itemCount: sorted.length,
          itemBuilder: (context, index) => BookFileCard(
            file: sorted[index],
            onDelete: onDelete,
            onQuality: onQuality,
          ),
        );
    }
  }

  List<Widget> _editions(
    ReadarrLocalizations strings, {
    required VoidCallback? onChange,
  }) {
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
          if (sorted.any((edition) => edition.id != null))
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.library_books_outlined),
                label: Text(strings.changeEdition),
                onPressed: onChange,
              ),
            ),
        ],
      ),
      SliverList.builder(
        itemCount: sorted.length,
        itemBuilder: (context, index) => _EditionRow(sorted[index]),
      ),
    ];
  }
}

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
          if (book.releaseDate case final date?)
            Text(strings.bookReleased(releaseDay(context, date))),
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

class _EditionRow extends StatelessWidget {
  const _EditionRow(this.edition);

  final Edition edition;

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final date = edition.releaseDate;
    final facts = [
      ...editionFacts(strings, edition),
      if (date != null)
        formatDay(context, DateTime(date.year, date.month, date.day)),
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(editionName(strings, edition)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (facts.isNotEmpty) Text(facts.join(strings.separator)),
          for (final identifier in editionIdentifiers(strings, edition))
            Text(identifier),
          if (edition.monitored) Text(strings.monitoredEdition),
        ],
      ),
    );
  }
}
