library;

import 'dart:async';
import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/calendar_tiles.dart';
import '../calendar/today.dart';
import '../wanted/wanted_search.dart';
import 'book_discover_data.dart';
import 'book_discover_logic.dart';
import 'book_discover_rail.dart';

class BookDiscoverPage extends StatelessWidget {
  const BookDiscoverPage({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(AppLocalizations.of(context).bookDiscoverTitle),
      actions: [BookDiscoverRefresh(instanceId: instanceId)],
    ),
    body: BookDiscoverBody(instanceId: instanceId),
  );
}

class BookDiscoverRefresh extends ConsumerWidget {
  const BookDiscoverRefresh({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listed = ref.watch(
      scopeProvider.select((scope) => bookShelfOf(scope, instanceId) != null),
    );
    if (!listed) return const SizedBox.shrink();
    return IconButton(
      icon: const Icon(Icons.refresh),
      tooltip: AppLocalizations.of(context).homeRefresh,
      onPressed: () => unawaited(reloadBookDiscover(ref, instanceId)),
    );
  }
}

Future<void> reloadBookDiscover(WidgetRef ref, String instanceId) async {
  ref.invalidate(bookSeriesReadProvider);
  await ref.read(bookShelfProvider(instanceId).notifier).reload();
}

class BookDiscoverBody extends ConsumerStatefulWidget {
  const BookDiscoverBody({required this.instanceId, super.key});

  final String instanceId;

  @override
  ConsumerState<BookDiscoverBody> createState() => _BookDiscoverBodyState();
}

class _BookDiscoverBodyState extends ConsumerState<BookDiscoverBody> {
  final _term = TextEditingController();
  final _monitoring = <ItemRef>{};
  String? _genre;

  String get _id => widget.instanceId;

  @override
  void dispose() {
    _term.dispose();
    super.dispose();
  }

  Future<void> _reload() => reloadBookDiscover(ref, _id);

  void _submit(String value) {
    final term = value.trim();
    if (term.isEmpty) return;
    unawaited(context.push<void>(searchTermLocation(term)));
  }

  void _open(Book book) => openItem(context, ref, book.ref, book.title);

  void _act(Book book, BookAction action) {
    switch (action) {
      case BookAction.search:
        unawaited(_search(book));
      case BookAction.monitor:
        unawaited(_monitor(book));
      case BookAction.none:
        break;
    }
  }

  Future<void> _search(Book book) async {
    final instance = ref.read(scopeProvider)?.instance(_id);
    if (instance == null) return;
    await searchWanted(context, ref, [
      (instance: instance, items: [book]),
    ], onRefresh: (_) => unawaited(_reload()));
  }

  Future<void> _monitor(Book book) async {
    final strings = AppLocalizations.of(context);
    final shelf = bookShelfOf(ref.read(scopeProvider), _id);
    if (shelf == null || !_monitoring.add(book.ref)) return;
    setState(() {});
    try {
      final result = await runAction<void>(
        context,
        action: () => shelf.setMonitored(MediaTarget(book.ref), true),
        acceptedMessage: strings.bookDiscoverMonitored(book.title),
        onRefresh: () => unawaited(_reload()),
      );
      if (result case Ok() || Err(error: NotFound())) await _reload();
    } finally {
      if (mounted) setState(() => _monitoring.remove(book.ref));
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final listed = ref.watch(
      scopeProvider.select((scope) => bookShelfOf(scope, _id) != null),
    );
    final shelf = ref.watch(bookShelfProvider(_id));
    final Widget body;
    if (!listed) {
      body = StateMessage(
        icon: Icons.explore_off_outlined,
        message: strings.bookDiscoverNoShelf,
      );
    } else {
      body = switch (shelf) {
        ViewLoading() => _Loading(strings: strings),
        ViewError() => StateMessage(
          icon: Icons.error_outline,
          message: strings.bookDiscoverFailed,
          action: TextButton(
            onPressed: () => unawaited(_reload()),
            child: Text(UiLocalizations.of(context).retry),
          ),
        ),
        ViewData(:final value, :final staleness) => _Suggestions(
          instanceId: _id,
          books: value,
          staleness: staleness,
          term: _term,
          genre: _genre,
          monitoring: _monitoring,
          onSubmit: _submit,
          onGenre: (genre) =>
              setState(() => _genre = _genre == genre ? null : genre),
          onGenreGone: () {
            if (mounted && _genre != null) setState(() => _genre = null);
          },
          onOpen: _open,
          onAct: _act,
          onReload: _reload,
        ),
      };
    }
    return body;
  }
}

class _Loading extends StatelessWidget {
  const _Loading({required this.strings});

  final AppLocalizations strings;

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      Semantics(
        liveRegion: true,
        label: strings.bookDiscoverReading,
        child: const SizedBox(height: 1),
      ),
      const SizedBox(height: 16),
      BookSkeletonRail(
        title: strings.bookDiscoverNextHeading,
        label: strings.bookDiscoverReading,
      ),
      const SizedBox(height: 16),
      BookSkeletonRail(
        title: strings.bookDiscoverNewHeading,
        label: strings.bookDiscoverReading,
      ),
    ],
  );
}

class _Suggestions extends ConsumerWidget {
  const _Suggestions({
    required this.instanceId,
    required this.books,
    required this.staleness,
    required this.term,
    required this.genre,
    required this.monitoring,
    required this.onSubmit,
    required this.onGenre,
    required this.onGenreGone,
    required this.onOpen,
    required this.onAct,
    required this.onReload,
  });

  final String instanceId;

  final List<Book> books;

  final Staleness? staleness;

  final TextEditingController term;

  final String? genre;

  final Set<ItemRef> monitoring;

  final ValueChanged<String> onSubmit;

  final ValueChanged<String> onGenre;

  final VoidCallback onGenreGone;

  final BookRailTap onOpen;

  final BookRailAct onAct;

  final Future<void> Function() onReload;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final today = calendarDate(ref.watch(todayProvider));
    final artwork = ref
        .watch(scopeProvider)
        ?.instance(instanceId)
        ?.context
        .artwork;
    final readAt = staleness?.fetchedAt;
    final window = seriesWindow(books);
    final series = window.authors.isEmpty
        ? null
        : ref.watch(
            bookSeriesReadProvider(SeriesRequest(instanceId, window.authors)),
          );
    final fresh = newFromAuthors(books, today);
    final soon = comingSoon(books, today);
    final genres = genreCounts(books);
    final busy = monitoring;
    final saved = staleness != null;

    String when(Book book) {
      final released = book.releaseDate;
      if (released == null) return '';
      final day = releaseDayOf(released);
      return formatDay(context, DateTime(day.year, day.month, day.day));
    }

    BookAction act(Book book) => switch (book.state) {
      ItemState.missing => BookAction.search,
      ItemState.unmonitored => BookAction.monitor,
      _ => BookAction.none,
    };

    final rails = <Widget>[];
    if (series != null) {
      switch (series) {
        case AsyncData(:final value):
          final next = nextInSeries(books, value.read);
          final notes = <Widget>[
            if (window.partial)
              _Note(
                strings.bookDiscoverSeriesWindow(
                  window.authors.length,
                  window.total,
                ),
              ),
            if (value.failed > 0)
              _Note(
                strings.bookDiscoverSeriesFailed(value.failed),
                retry: () {
                  ref.invalidate(bookSeriesReadProvider);
                },
              ),
          ];
          if (next.isNotEmpty) {
            rails.add(
              BookRail(
                title: strings.bookDiscoverNextHeading,
                note: strings.bookDiscoverNextNote,
                readAt: readAt,
                items: [
                  for (final entry in next)
                    BookRailItem(
                      book: entry.book,
                      reason: entry.position == null
                          ? entry.seriesTitle
                          : strings.bookDiscoverBookOfSeries(
                              entry.position!,
                              entry.seriesTitle,
                            ),
                      action: act(entry.book),
                    ),
                ],
                artwork: artwork,
                busy: busy,
                actionsOff: saved,
                onOpen: onOpen,
                onAct: onAct,
                footer: notes,
              ),
            );
          } else if (notes.isNotEmpty) {
            rails.add(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [_Title(strings.bookDiscoverNextHeading), ...notes],
              ),
            );
          }
        case AsyncLoading() || AsyncError():
          rails.add(
            BookSkeletonRail(
              title: strings.bookDiscoverNextHeading,
              label: strings.bookDiscoverSeriesReading,
            ),
          );
      }
    }
    if (fresh.isNotEmpty) {
      rails.add(
        BookRail(
          title: strings.bookDiscoverNewHeading,
          note: strings.bookDiscoverNewNote,
          readAt: readAt,
          items: [
            for (final book in fresh)
              BookRailItem(
                book: book,
                reason: strings.bookDiscoverReleased(when(book)),
                action: BookAction.monitor,
              ),
          ],
          artwork: artwork,
          busy: busy,
          actionsOff: saved,
          onOpen: onOpen,
          onAct: onAct,
        ),
      );
    }
    if (soon.isNotEmpty) {
      rails.add(
        BookRail(
          title: strings.bookDiscoverSoonHeading,
          note: strings.bookDiscoverSoonNote,
          readAt: readAt,
          items: [
            for (final book in soon)
              BookRailItem(
                book: book,
                reason: strings.bookDiscoverOut(when(book)),
              ),
          ],
          artwork: artwork,
          onOpen: onOpen,
          onAct: onAct,
        ),
      );
    }

    final inGenre = genre == null
        ? const <Book>[]
        : booksOfGenre(books, genre!);
    final chosen = inGenre.isEmpty ? null : genre;
    if (genre != null && chosen == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onGenreGone());
    }
    final width = PosterCard.widthFor(MediaQuery.sizeOf(context).width);
    final cell = PosterCard.heightFor(context, width: width, reason: true);
    final empty = rails.isEmpty && genres.isEmpty;

    return RefreshIndicator(
      onRefresh: onReload,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(PosterRail.margin),
              child: TextField(
                controller: term,
                textInputAction: TextInputAction.search,
                onSubmitted: onSubmit,
                decoration: InputDecoration(
                  labelText: strings.bookDiscoverSearchLabel,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: ListenableBuilder(
                    listenable: term,
                    builder: (context, _) => IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      tooltip: strings.bookDiscoverSearchAction,
                      icon: const Icon(Icons.arrow_forward),
                      onPressed: () => onSubmit(term.text),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (staleness != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  PosterRail.margin,
                  0,
                  PosterRail.margin,
                  8,
                ),
                child: Text(
                  strings.bookDiscoverActionsOff,
                  style: CinemaText.reason(context),
                ),
              ),
            ),
          if (staleness case Staleness(:final failure?))
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PosterRail.margin,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${strings.bookDiscoverRefreshFailed} '
                        '${failureMessage(context, failure)}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    TextButton(
                      onPressed: () => unawaited(onReload()),
                      child: Text(UiLocalizations.of(context).retry),
                    ),
                  ],
                ),
              ),
            ),
          if (chosen == null)
            SliverList.separated(
              itemCount: rails.length,
              itemBuilder: (context, index) => rails[index],
              separatorBuilder: (context, index) => const SizedBox(height: 16),
            ),
          if (genres.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  PosterRail.margin,
                  16,
                  PosterRail.margin,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        strings.bookDiscoverGenresHeading,
                        style: CinemaText.railHeading(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    LayoutBuilder(
                      builder: (context, box) => Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final entry in genres)
                            MergeSemantics(
                              child: Semantics(
                                expanded: entry.name == chosen,
                                child: ChoiceChip(
                                  selected: entry.name == chosen,
                                  showCheckmark: true,
                                  label: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth: math.max(0, box.maxWidth - 96),
                                    ),
                                    child: Text(
                                      strings.bookDiscoverGenreChip(
                                        entry.name,
                                        entry.count,
                                      ),
                                      softWrap: true,
                                    ),
                                  ),
                                  onSelected: (_) => onGenre(entry.name),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (chosen != null) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  PosterRail.margin,
                  16,
                  PosterRail.margin,
                  8,
                ),
                child: Semantics(
                  header: true,
                  child: Text(
                    strings.bookDiscoverGenreGrid(chosen, inGenre.length),
                    style: CinemaText.railHeading(context),
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: PosterRail.margin,
              ),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: width + PosterCard.gap * 2,
                  mainAxisExtent: cell + PosterCard.gap * 2,
                  crossAxisSpacing: PosterCard.gap,
                ),
                itemCount: inGenre.length,
                itemBuilder: (context, index) {
                  final book = inGenre[index];
                  return Align(
                    alignment: AlignmentDirectional.topStart,
                    child: PosterCard(
                      key: ValueKey(book.ref),
                      kind: MediaKind.book,
                      images: book.images,
                      artwork: artwork,
                      title: book.title,
                      width: width,
                      reason: book.parentTitle,
                      chip: stateChip(context, book.state),
                      index: index,
                      count: inGenre.length,
                      onTap: () => onOpen(book),
                    ),
                  );
                },
              ),
            ),
          ],
          if (empty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(PosterRail.margin),
                child: Text(
                  strings.bookDiscoverEmpty,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: PosterRail.margin),
    child: Semantics(
      header: true,
      child: Text(text, style: CinemaText.railHeading(context)),
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text, {this.retry});

  final String text;

  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: PosterRail.margin),
    child: Row(
      children: [
        Expanded(child: Text(text, style: CinemaText.reason(context))),
        if (retry != null)
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: retry,
            child: Text(UiLocalizations.of(context).retry),
          ),
      ],
    ),
  );
}
