import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import 'author_books.dart';
import 'author_steps.dart';
import 'detail_parts.dart';
import 'page_facts.dart';
import 'readarr_actions.dart';
import 'readarr_controllers.dart';
import 'readarr_sources.dart';

class AuthorScreen extends ConsumerWidget {
  const AuthorScreen({
    required this.sources,
    required this.authorId,
    super.key,
  });

  final ReadarrSources sources;

  final int authorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = sources.author(authorId);
    final key = (sources, item);
    final state = ref.watch(authorProvider(key));
    final books = ref.watch(booksProvider(key));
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
        ..invalidate(optionsProvider(sources))
        ..invalidate(renamingProvider(sources));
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
    final facts = [
      ...authorFacts(
        context,
        strings,
        author,
        list,
        now: DateTime.now().toUtc(),
      ),
      ..._facts(strings, options),
    ];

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
            AuthorSteps(sourcesKey: key),
            DetailSlot(DetailSlotName.downloadProgress, item: author.ref),
            if (overview != null && overview.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(overview),
            ],
            SectionTitle(strings.details),
            if (facts.isNotEmpty) FactList(facts),
            NewItemsFact(
              name: strings.newBooksFact,
              value: author.monitorNewItems,
              allWord: strings.monitorNewItemsAll,
              noneWord: strings.monitorNewItemsNone,
              newerWord: strings.monitorNewItemsNew,
              explanation: strings.newBooksNotMonitored,
              editLabel: strings.editAuthor,
              onEdit: isStale
                  ? null
                  : () => unawaited(openAuthorEdit(ref, sources, author.ref)),
            ),
            if (author.links.isNotEmpty) ...[
              SectionTitle(strings.linksTitle),
              ExternalLinks(author.links),
            ],
          ],
        ),
        AuthorBooks(
          sources: sources,
          author: author,
          books: books,
          isStale: isStale,
          onRetry: onRetry,
        ),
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

class _Header extends StatelessWidget {
  const _Header({required this.sources, required this.author});

  final ReadarrSources sources;
  final Author author;

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final theme = Theme.of(context);
    final wide = author.images.any(
      (image) =>
          image.type == MediaImageType.fanart ||
          image.type == MediaImageType.banner,
    );
    final header = CoverBeside(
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
          if (author.bookCount > 0) ...[
            const SizedBox(height: 8),
            _BooksOnDisk(author: author),
          ],
        ],
      ),
    );
    if (!wide) return header;
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Artwork(
              images: author.images,
              types: const [MediaImageType.fanart, MediaImageType.banner],
              loader: sources.artwork,
              width: constraints.maxWidth < 480 ? constraints.maxWidth : 480,
              aspectRatio: 16 / 9,
            ),
          ),
          const SizedBox(height: 16),
          header,
        ],
      ),
    );
  }
}

class _BooksOnDisk extends StatelessWidget {
  const _BooksOnDisk({required this.author});

  final Author author;

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final onDisk = author.availableBookCount.clamp(0, author.bookCount);
    final tone =
        (onDisk >= author.bookCount ? ItemState.downloaded : ItemState.partial)
            .tone(context);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(strings.seriesOnDisk(onDisk, author.bookCount)),
          const SizedBox(height: 4),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: onDisk / author.bookCount,
              color: tone.accent,
              backgroundColor: tone.container,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ],
      ),
    );
  }
}
