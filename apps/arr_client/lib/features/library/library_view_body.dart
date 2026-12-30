import 'dart:async';
import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/destination_panes.dart';
import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../activity/queue/queue_watch.dart';
import '../server_commands/server_commands_page.dart';
import 'empty_next_steps.dart';
import 'library_active_filters.dart';
import 'library_controller.dart';
import 'library_details.dart' show tileState;
import 'library_display_data.dart';
import 'library_display_sheet.dart';
import 'library_downloads.dart';
import 'library_entry.dart';
import 'library_facts.dart';
import 'library_fast_scroll.dart';
import 'library_fast_scroll_index.dart';
import 'library_fast_scroll_labels.dart';
import 'library_filter_sheet.dart';
import 'library_legend_sheet.dart';
import 'library_notices.dart';
import 'library_overview_tile.dart';
import 'library_query.dart';
import 'library_quick_filters.dart';
import 'library_source.dart';
import 'library_state.dart';
import 'library_tiles.dart';
import 'library_toolbar.dart';
import 'manage/bulk_dispatch.dart' show selectionAfterSent;
import 'manage/search_progress.dart';
import 'manage/selection_actions.dart';
import 'manage/selection_bar.dart';
import 'saved_filter_row.dart';

double _gridPosterWidth(PosterSize size) => switch (size) {
  PosterSize.small => 88,
  PosterSize.medium => 112,
  PosterSize.large => 144,
};

const _gridSpacing = 8.0;

int _gridColumns(BuildContext context, double available, PosterSize size) {
  final scale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
    1.0,
    1.5,
  );
  return math.max(
    2,
    (available + _gridSpacing) ~/
        (_gridPosterWidth(size) * scale + _gridSpacing),
  );
}

class LibraryViewBody extends ConsumerStatefulWidget {
  const LibraryViewBody({required this.kind, this.header, super.key});

  final MediaKind kind;

  final Widget? header;

  @override
  ConsumerState<LibraryViewBody> createState() => _LibraryViewBodyState();
}

class _LibraryViewBodyState extends ConsumerState<LibraryViewBody> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _selectionScroll = ScrollController();
  late final AppLifecycleListener _lifecycle;

  var _onScreen = false;

  Set<ItemRef>? _selected;

  var _sending = false;

  List<LibraryEntry>? _fastEntries;
  String? _fastField;
  Locale? _fastLocale;
  var _fastIndex = FastScrollIndex.empty;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (_onScreen) _refreshIfOld();
      },
    );
    ref.listenManual(libraryProvider(widget.kind), (previous, next) {
      final view = next.view;
      if (view == null) return;
      if (_text.text != view.filters.text) _text.text = view.filters.text;
      final before = previous?.view;
      if (before != null && before != view && _scroll.hasClients) {
        _scroll.jumpTo(0);
      }
    }, fireImmediately: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final onScreen =
        TickerMode.valuesOf(context).enabled &&
        ShellCurrent.of(context) &&
        (ModalRoute.isCurrentOf(context) ?? true);
    if (onScreen && !_onScreen) _refreshIfOld();
    _onScreen = onScreen;
  }

  void _refreshIfOld() {
    scheduleMicrotask(() {
      if (mounted) unawaited(_controller.refreshIfOld());
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _text.dispose();
    _scroll.dispose();
    _selectionScroll.dispose();
    super.dispose();
  }

  bool get _series => widget.kind == MediaKind.series;

  bool get _artists => widget.kind == MediaKind.artist;

  bool get _authors => widget.kind == MediaKind.author;

  bool get _books => widget.kind == MediaKind.book;

  bool get _rich =>
      _series ||
      _artists ||
      _authors ||
      _books ||
      widget.kind == MediaKind.movie;

  bool get _showsStatus => _series || _artists || _authors;

  IconData get _emptyIcon => switch (widget.kind) {
    MediaKind.series => Icons.tv_outlined,
    MediaKind.artist => Icons.library_music_outlined,
    MediaKind.author => Icons.person_outline,
    MediaKind.book => Icons.menu_book_outlined,
    _ => Icons.movie_outlined,
  };

  LibraryController get _controller =>
      ref.read(libraryProvider(widget.kind).notifier);

  FastScrollIndex _fastScrollFor(LibraryState state, LibraryView view) {
    final entries = state.visible;
    final locale = Localizations.localeOf(context);
    if (identical(entries, _fastEntries) &&
        view.sort.field == _fastField &&
        locale == _fastLocale) {
      return _fastIndex;
    }
    _fastEntries = entries;
    _fastField = view.sort.field;
    _fastLocale = locale;
    if (entries.length < fastScrollMinimumItems) {
      return _fastIndex = FastScrollIndex.empty;
    }
    final names = {
      for (final source in state.shown) source.id: namesOf(source.options),
    };
    return _fastIndex = FastScrollIndex.build(
      entries,
      fastScrollLabeler(
        context,
        LibrarySortField.of(view.sort.field),
        (id) => names[id] ?? const LibraryNames(),
      ),
    );
  }

  void _select(Set<ItemRef>? selected) => setState(() => _selected = selected);

  void _toggle(ItemRef item) {
    final selected = {...?_selected};
    if (!selected.remove(item)) selected.add(item);
    _select(selected);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(libraryProvider(widget.kind));
    final panes = ListDetail.of(context);
    final shown = _viewState(state);
    final skeletonLayout = _skeletonLayout(state);
    final skeletonDisplay = _rich && state.view != null
        ? ref
              .watch(libraryDisplayProvider(widget.kind))
              .of(skeletonLayout, kind: widget.kind)
        : const LibraryDisplay(shown: {LibraryDetail.title});
    final scaffold = StateScaffold<LibraryState>(
      state: shown,
      skeleton: (_) => _skeleton(skeletonLayout, skeletonDisplay),
      onRetry: () => unawaited(_controller.refresh()),
      builder: (context, state, {required isStale}) => _content(state, panes),
    );
    final header = widget.header;
    if (header == null || shown is ViewData) return scaffold;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Expanded(child: scaffold),
      ],
    );
  }

  LibraryLayout _skeletonLayout(LibraryState state) {
    final layout = state.view?.layout;
    if (layout == null) return LibraryLayout.grid;
    return _rich || layout != LibraryLayout.overview
        ? layout
        : LibraryLayout.grid;
  }

  Widget _skeleton(LibraryLayout layout, LibraryDisplay display) {
    if (layout != LibraryLayout.grid) {
      return PosterListSkeleton(
        itemExtent: LibraryListTile.height(
          context,
          kind: widget.kind,
          display: display,
        ),
        posterWidth: LibraryListTile.posterWidth,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
        final available = constraints.maxWidth - 2 * margin;
        final columns = _gridColumns(context, available, display.posterSize);
        final width = (available - (columns - 1) * _gridSpacing) / columns;
        return PosterGridSkeleton(
          columns: columns,
          posterWidth: width,
          extent: LibraryGridTile.height(
            context,
            width,
            showsInstance: false,
            kind: widget.kind,
            display: display,
          ),
          padding: EdgeInsets.fromLTRB(margin, 4, margin, margin),
          crossSpacing: _gridSpacing,
          mainSpacing: _gridSpacing * 2,
        );
      },
    );
  }

  static ViewState<LibraryState> _viewState(LibraryState state) {
    if (state.view == null || state.sources.isEmpty) return const ViewLoading();
    if (state.sources.length > 1) return ViewData(state);
    final source = state.sources.single;
    if (source.entries != null) return ViewData(state);
    final failure = source.isLoading ? null : source.failure;
    return failure == null ? const ViewLoading() : ViewError(failure);
  }

  Widget _content(LibraryState state, ListDetail? panes) {
    final view = state.view!;
    final strings = AppLocalizations.of(context);
    final refreshing = state.shown.any(
      (source) => source.isLoading && source.fetchedAt == null,
    );
    final commandServices = _commandServices(state);
    final fast = _fastScrollFor(state, view);
    final selected = _selected?.intersection({
      for (final entry in state.visible) entry.item.ref,
    });
    Widget columnWithin(BoxConstraints size) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (selected != null)
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: size.maxHeight * 0.6),
            child: Scrollbar(
              controller: _selectionScroll,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _selectionScroll,
                child: _selectionBar(state, selected),
              ),
            ),
          )
        else
          LibraryToolbar(
            view: view,
            sortFields: LibrarySortField.offered(state.ordering),
            text: _text,
            activeFilters: activeFilterCount(state),
            onText: _controller.setText,
            onSort: _controller.setSort,
            onFilters: () =>
                unawaited(showLibraryFilters(context, widget.kind)),
            onLayout: _controller.setLayout,
            layouts: _rich
                ? LibraryLayout.values
                : const [LibraryLayout.grid, LibraryLayout.list],
            onDisplay: _rich
                ? () => unawaited(
                    showLibraryDisplay(context, widget.kind, view.layout),
                  )
                : null,
            onSelect: _books || state.visible.isEmpty
                ? null
                : () => _select({}),
            onLegend: _series || widget.kind == MediaKind.movie
                ? () => unawaited(showLibraryLegend(context, widget.kind))
                : null,
            onServerCommands: commandServices == null
                ? null
                : () => unawaited(openServerCommands(context, commandServices)),
          ),
        if (selected == null && state.ordering != null)
          QuickFilters(
            choices: quickChoices(state.ordering!),
            selected: quickSelected(view.filters),
            onChoose: _controller.chooseQuick,
          ),
        if (selected == null) SavedFilterRow(kind: widget.kind),
        if (selected == null)
          if (activeFilters(state, strings) case final active
              when active.isNotEmpty)
            ActiveFilterRow(
              filters: active,
              onRemove: (filter) =>
                  _controller.setFilters(filter.remove(view.filters)),
            ),
        SizedBox(
          height: 4,
          child: refreshing
              ? LinearProgressIndicator(
                  semanticsLabel: strings.libraryRefreshing,
                )
              : null,
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight / 2,
                  ),
                  child: SingleChildScrollView(
                    primary: false,
                    child: SearchProgress(
                      kind: widget.kind,
                      instanceIds: {
                        for (final source in state.shown) source.id,
                      },
                    ),
                  ),
                ),
                Expanded(
                  child: LibraryFastScroll(
                    controller: _scroll,
                    index: fast,
                    group: FastScrollGroup.of(
                      LibrarySortField.of(view.sort.field),
                    ),
                    child: RefreshIndicator(
                      onRefresh: _controller.refresh,
                      child: Scrollbar(
                        controller: _scroll,
                        interactive: !fast.isUseful,
                        child: CustomScrollView(
                          key: PageStorageKey('library ${widget.kind.name}'),
                          controller: _scroll,
                          physics: const AlwaysScrollableScrollPhysics(),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          slivers: [
                            if (widget.header case final header?
                                when selected == null)
                              SliverToBoxAdapter(child: header),
                            if (state.sources.length > 1 && selected == null)
                              SliverToBoxAdapter(child: _scopes(state)),
                            SliverToBoxAdapter(
                              child: LibraryNotices(
                                state: state,
                                onRetry: (id) =>
                                    unawaited(_controller.retry(id)),
                              ),
                            ),
                            _items(state, selected, panes),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    final column = LayoutBuilder(
      builder: (context, size) => columnWithin(size),
    );
    return ListBack(
      active: selected != null,
      onBack: () => _select(null),
      child: _rich ? QueueWatch(child: column) : column,
    );
  }

  List<({String id, String name})>? _commandServices(LibraryState state) {
    if (widget.kind != MediaKind.series && widget.kind != MediaKind.movie) {
      return null;
    }
    return commandServicesOf([for (final source in state.shown) source.active]);
  }

  Widget _selectionBar(LibraryState state, Set<ItemRef> selected) {
    final strings = AppLocalizations.of(context);
    final items = [
      for (final entry in state.visible)
        if (selected.contains(entry.item.ref)) entry.item,
    ];
    final involved = [
      for (final shown in state.shown)
        if (selected.any((ref) => ref.instanceId == shown.id)) shown,
    ];
    final source = involved.length == 1 ? involved.single : null;
    final staleOnes = [
      for (final shown in involved)
        if (shown.fetchedAt != null || shown.failure != null) shown,
    ];
    final stale = staleOnes.isNotEmpty;
    final idle = involved.isNotEmpty && !stale && !_sending;
    final actionable = source != null && idle;
    final editable = idle;
    return SelectionBar(
      count: items.length,
      instanceName: state.shown.length > 1 ? source?.name : null,
      note: stale
          ? strings.selectionStale(staleOnes.first.name)
          : state.shown.length > 1
          ? strings.selectionOneService
          : null,
      onCancel: () => _select(null),
      showSearch:
          source == null ||
          source.active.capability(CapabilityKind.command) != null,
      onSearch: actionable
          ? () => unawaited(
              searchSelection(
                context,
                ref,
                source.active,
                items,
                onStarted: () {
                  if (mounted) _select(null);
                },
              ),
            )
          : null,
      onEdit: editable ? () => _bulk(editSelection, involved, items) : null,
      showBulk: involved.any(
        (shown) =>
            shown.active.capability(CapabilityKind.library) is LibraryBulk,
      ),
      onMonitoring: editable
          ? () => _bulk(monitorSelection, involved, items)
          : null,
      onRename: editable ? () => _rename(involved, items) : null,
      onDelete: editable ? () => _bulk(deleteSelection, involved, items) : null,
    );
  }

  void _rename(List<LibrarySource> involved, List<LibraryItem> items) {
    final asked = _selected;
    _bulk(
      (context, ref, sources, items, {required onSending, required onSent}) =>
          renameSelection(
            context,
            ref,
            sources,
            items,
            stillWanted: () => identical(_selected, asked),
            onSending: onSending,
            onSent: onSent,
          ),
      involved,
      items,
    );
  }

  void _bulk(
    Future<void> Function(
      BuildContext context,
      WidgetRef ref,
      List<LibrarySource> sources,
      List<LibraryItem> items, {
      required VoidCallback onSending,
      required void Function(Set<ItemRef> accepted) onSent,
    })
    action,
    List<LibrarySource> involved,
    List<LibraryItem> items,
  ) => unawaited(
    action(
      context,
      ref,
      involved,
      items,
      onSending: () {
        if (mounted) setState(() => _sending = true);
      },
      onSent: (accepted) {
        if (!mounted) return;
        setState(() {
          _sending = false;
          _selected = selectionAfterSent(_selected, accepted);
        });
      },
    ),
  );

  Widget _scopes(LibraryState state) {
    final strings = AppLocalizations.of(context);
    final scope = state.scopeId;
    return LayoutBuilder(
      builder: (context, constraints) => Padding(
        padding: EdgeInsets.symmetric(
          horizontal: screenMargin(constraints.maxWidth),
        ),
        child: Wrap(
          spacing: 8,
          children: [
            WrappingChip.choice(
              label: strings.libraryAllServices,
              selected: scope == null,
              onSelected: (_) => _controller.setScope(null),
            ),
            for (final source in state.sources)
              WrappingChip.choice(
                label: source.name,
                selected: scope == source.id,
                onSelected: (_) => _controller.setScope(source.id),
              ),
          ],
        ),
      ),
    );
  }

  Widget _items(LibraryState state, Set<ItemRef>? selected, ListDetail? panes) {
    final entries = state.visible;
    if (entries.isEmpty) {
      if (state.total > 0) {
        final strings = AppLocalizations.of(context);
        return SliverFillRemaining(
          child: StateMessage(
            icon: Icons.filter_list_off,
            message: strings.libraryNoMatch,
            announce: true,
            action: FilledButton(
              onPressed: _controller.clearFilters,
              child: Text(strings.libraryClearFilters),
            ),
          ),
        );
      }
      if (state.shown.any((source) => source.entries == null)) {
        return const SliverToBoxAdapter();
      }
      final strings = AppLocalizations.of(context);
      final old = state.shown.any((source) => source.fetchedAt != null);
      final scope = ref.watch(scopeProvider);
      final ids = [for (final source in state.shown) source.id];
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(
              screenMargin(MediaQuery.sizeOf(context).width),
            ),
            child: old
                ? EmptyStateBody(
                    icon: _emptyIcon,
                    message: strings.libraryEmptyStale(widget.kind.name),
                  )
                : EmptyStateBody(
                    icon: _emptyIcon,
                    message: switch (widget.kind) {
                      MediaKind.series => strings.libraryNoSeries,
                      MediaKind.artist => strings.libraryNoArtists,
                      MediaKind.author => strings.libraryNoAuthors,
                      MediaKind.book => strings.libraryNoBooks,
                      _ => strings.libraryNoMovies,
                    },
                    note: strings.libraryEmptyNote,
                    actions: libraryNextSteps(context, scope, ids, widget.kind),
                  ),
          ),
        ),
      );
    }
    final showsInstance = state.shown.length > 1;
    final showsStatus =
        _showsStatus ||
        (widget.kind == MediaKind.movie &&
            movieSummaryOf(state).belowCutoff > 0);
    final names = {for (final source in state.shown) source.id: source.name};
    final artwork = {
      for (final source in state.shown)
        source.id: source.active.context.artwork,
    };
    Key keyOf(LibraryEntry entry) => ValueKey(entry.item.ref);

    final lockedTo = selected == null || selected.isEmpty
        ? null
        : selected.first.instanceId;
    bool? marked(LibraryEntry entry) => selected?.contains(entry.item.ref);
    VoidCallback? tap(LibraryEntry entry) {
      if (selected == null) return () => _open(state, entry, panes);
      if (lockedTo != null && lockedTo != entry.instanceId) return null;
      return () => _toggle(entry.item.ref);
    }

    VoidCallback? longPress(LibraryEntry entry) =>
        selected == null && !_books ? () => _toggle(entry.item.ref) : null;

    bool open(LibraryEntry entry) => panes?.shown == _paneId(entry);

    final marks = widget.kind == MediaKind.series
        ? ref.watch(seenMarksProvider).value
        : null;
    final now = DateTime.now().toUtc();
    SeriesNews? newsOf(LibraryEntry entry) => switch ((marks, entry.item)) {
      (final marks?, final Series series) => SeriesNews.of(
        series,
        marks[entry.instanceId]?[series.ref.remoteId],
        now: now,
      ),
      _ => null,
    };

    final downloads = _series
        ? ref.watch(seriesDownloadsProvider)
        : const SeriesDownloads();
    final movieDownloads = widget.kind == MediaKind.movie
        ? ref.watch(movieDownloadsProvider)
        : const MovieDownloads();
    final view = state.view!;
    final layout = _rich || view.layout != LibraryLayout.overview
        ? view.layout
        : LibraryLayout.grid;
    final display = _rich
        ? ref
              .watch(libraryDisplayProvider(widget.kind))
              .of(layout, kind: widget.kind)
        : const LibraryDisplay(shown: {LibraryDetail.title});
    final detailNames = {
      for (final source in state.shown) source.id: namesOf(source.options),
    };
    LibraryNames namesFor(LibraryEntry entry) =>
        detailNames[entry.instanceId] ?? const LibraryNames();
    VoidCallback? search(LibraryEntry entry) {
      if (!_rich || !display.shows(LibraryDetail.searchAction)) return null;
      if (entry.item is Movie &&
          tileState(entry.item, movieDownloads.of(entry.item.ref)) !=
              ItemState.missing) {
        return null;
      }
      final source = state.source(entry.instanceId);
      final commands = source?.active.capability(CapabilityKind.command);
      if (source == null ||
          commands == null ||
          source.fetchedAt != null ||
          source.failure != null ||
          !commands.supports(
            CommandAction.search,
            MediaTarget(entry.item.ref),
          )) {
        return null;
      }
      return () => unawaited(
        searchSelection(context, ref, source.active, [
          entry.item,
        ], onStarted: () {}),
      );
    }

    final field = LibrarySortField.of(view.sort.field);
    final options = {
      for (final source in state.shown) source.id: namesOf(source.options),
    };
    LibraryFact? factFor(LibraryEntry entry) =>
        factOf(entry, field, options[entry.instanceId] ?? const LibraryNames());
    String? fact(LibraryEntry entry) => field == LibrarySortField.author
        ? null
        : factText(context, field, factFor(entry));
    String? factLabel(LibraryEntry entry) => field == LibrarySortField.author
        ? null
        : factText(context, field, factFor(entry), spoken: true);
    final showsFact =
        field != LibrarySortField.title &&
        field != LibrarySortField.year &&
        field != LibrarySortField.author;
    if (layout == LibraryLayout.overview) {
      return SliverList.builder(
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final entry = entries[index];
          return LibraryOverviewTile(
            key: keyOf(entry),
            entry: entry,
            artwork: artwork[entry.instanceId]!,
            display: display,
            names: namesFor(entry),
            news: newsOf(entry),
            downloading: downloads.of(entry.item.ref),
            download: movieDownloads.of(entry.item.ref),
            instanceName: showsInstance ? names[entry.instanceId] : null,
            onTap: tap(entry),
            onLongPress: longPress(entry),
            onSearch: search(entry),
            selected: marked(entry),
            current: open(entry),
            now: now,
          );
        },
      );
    }
    if (layout == LibraryLayout.list) {
      return SliverFixedExtentList.builder(
        itemExtent: LibraryListTile.height(
          context,
          showsNews: widget.kind == MediaKind.series,
          showsFact: showsFact && state.ordering != null,
          showsStatus: showsStatus,
          showsDownload: movieDownloads.hasProgress,
          kind: widget.kind,
          display: display,
        ),
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final entry = entries[index];
          return LibraryListTile(
            key: keyOf(entry),
            entry: entry,
            artwork: artwork[entry.instanceId]!,
            news: newsOf(entry),
            downloading: downloads.of(entry.item.ref),
            download: movieDownloads.of(entry.item.ref),
            fact: fact(entry),
            factLabel: factLabel(entry),
            showsStatus: showsStatus,
            display: display,
            names: namesFor(entry),
            onSearch: search(entry),
            instanceName: showsInstance ? names[entry.instanceId] : null,
            onTap: tap(entry),
            onLongPress: longPress(entry),
            selected: marked(entry),
            current: open(entry),
            now: now,
          );
        },
      );
    }
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.crossAxisExtent);
        final available = constraints.crossAxisExtent - 2 * margin;
        final columns = _gridColumns(context, available, display.posterSize);
        final width = (available - (columns - 1) * _gridSpacing) / columns;
        return SliverPadding(
          padding: EdgeInsets.fromLTRB(margin, 4, margin, margin),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: _gridSpacing * 2,
              crossAxisSpacing: _gridSpacing,
              mainAxisExtent: LibraryGridTile.height(
                context,
                width,
                showsInstance: showsInstance,
                showsFact: showsFact,
                showsStatus: showsStatus,
                kind: widget.kind,
                display: display,
              ),
            ),
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final entry = entries[index];
              return LibraryGridTile(
                key: keyOf(entry),
                entry: entry,
                artwork: artwork[entry.instanceId]!,
                width: width,
                news: newsOf(entry),
                downloading: downloads.of(entry.item.ref),
                download: movieDownloads.of(entry.item.ref),
                fact: fact(entry),
                factLabel: factLabel(entry),
                showsFact: showsFact,
                showsStatus: showsStatus,
                display: display,
                names: namesFor(entry),
                onSearch: search(entry),
                instanceName: showsInstance ? names[entry.instanceId] : null,
                onTap: tap(entry),
                onLongPress: longPress(entry),
                selected: marked(entry),
                current: open(entry),
                now: now,
                heroTag: panes?.isSplit ?? false
                    ? null
                    : libraryHeroTag(entry.item.ref),
              );
            },
          ),
        );
      },
    );
  }

  static PaneId _paneId(LibraryEntry entry) =>
      (instanceId: entry.instanceId, item: entry.item.ref);

  void _open(LibraryState state, LibraryEntry entry, ListDetail? panes) {
    final active = state.source(entry.instanceId)?.active;
    final library = active?.capability(CapabilityKind.library);
    if (library == null) return;
    String location;
    try {
      location = library.detailRoute(entry.item.ref).location;
    } on UnimplementedError {
      location = itemPlaceholderLocation(entry.instanceId, entry.item.title);
    }
    openFromList(context, panes, id: _paneId(entry), location: location);
  }
}
