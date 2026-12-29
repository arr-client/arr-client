import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/extras.dart';
import '../l10n/generated/seerr_localizations.dart';
import '../routes.dart';
import 'discover_controller.dart';
import 'discover_grid.dart';
import 'discover_layout.dart';
import 'labels.dart';
import 'request_look.dart';
import 'seerr_source.dart';
import 'title_extras.dart';
import 'title_parts.dart';

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({
    required this.source,
    required this.name,
    required this.offersQuota,
    this.start,
    this.category,
    super.key,
  });

  final SeerrSource source;

  final FacetStart? start;

  final DiscoveryCategory? category;

  final String name;

  final bool offersQuota;

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  final _term = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _term.dispose();
    _scroll.dispose();
    super.dispose();
  }

  DiscoverScope get _scope =>
      (source: widget.source, start: widget.start, category: widget.category);

  DiscoverController get _controller =>
      ref.read(discoverProvider(_scope).notifier);

  void _choose(LibraryLayout layout) {
    final position = _scroll.positions.lastOrNull;
    final share = position == null || position.maxScrollExtent <= 0
        ? 0.0
        : position.pixels / position.maxScrollExtent;
    unawaited(
      ref.read(discoverLayoutProvider(widget.source).notifier).choose(layout),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final now = _scroll.positions.lastOrNull;
      if (!mounted || now == null) return;
      now.jumpTo(share * now.maxScrollExtent);
    });
  }

  void _search() {
    unawaited(
      _controller.show(
        categoryQuery(
          ref.read(discoverProvider(_scope)).query.category,
          term: _term.text.trim(),
        ),
      ),
    );
  }

  void _submit() {
    FocusManager.instance.primaryFocus?.unfocus();
    _search();
  }

  void _browse(DiscoveryCategory category) {
    FocusManager.instance.primaryFocus?.unfocus();
    _term.clear();
    unawaited(_controller.show(categoryQuery(category)));
  }

  void _browseFacet(DiscoveryMediaType type, DiscoveryFacet facet) {
    FocusManager.instance.primaryFocus?.unfocus();
    _term.clear();
    unawaited(_controller.show(facetQuery(type, facet)));
  }

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final state = ref.watch(discoverProvider(_scope));
    final layout = ref.watch(discoverLayoutProvider(widget.source));
    final grid = layout == LibraryLayout.grid;
    Future<void> refresh() => _controller.refresh();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.name),
        actions: [
          IconButton(
            icon: Icon(
              grid ? Icons.view_list_outlined : Icons.grid_view_outlined,
            ),
            tooltip: grid ? strings.layoutList : strings.layoutGrid,
            style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () =>
                _choose(grid ? LibraryLayout.list : LibraryLayout.grid),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.refresh,
            onPressed: () => unawaited(refresh()),
          ),
          IconButton(
            icon: const Icon(Icons.account_circle_outlined),
            tooltip: strings.accountTitle,
            onPressed: () => unawaited(
              context.push<void>(
                ModuleRoute(
                  instanceId: widget.source.instanceId,
                  path: accountPattern,
                ).location,
              ),
            ),
          ),
          if (widget.offersQuota)
            IconButton(
              icon: const Icon(Icons.data_usage),
              tooltip: strings.quotaTitle,
              onPressed: () => unawaited(
                context.push<void>(
                  ModuleRoute(
                    instanceId: widget.source.instanceId,
                    path: quotaPattern,
                  ).location,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final margin = screenMargin(constraints.maxWidth);
            final header = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(margin, 8, margin, 0),
                  child: TextField(
                    controller: _term,
                    onSubmitted: (_) => _submit(),
                    onChanged: (term) {
                      if (term.isEmpty) _search();
                    },
                    textInputAction: TextInputAction.search,
                    onTapOutside: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    decoration: InputDecoration(
                      labelText: strings.searchLabel,
                      isDense: true,
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.search),
                        tooltip: strings.searchSubmit,
                        onPressed: _submit,
                      ),
                    ),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(
                    horizontal: margin,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      for (final category in DiscoveryCategory.values)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoiceChip(
                            label: Text(categoryLabel(strings, category)),
                            selected:
                                state.query.term.isEmpty &&
                                state.query.facet == null &&
                                state.query.category == category,
                            onSelected: (_) => _browse(category),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: margin),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      WrappingChip.filter(
                        label: strings.genresToggle,
                        selected: state.genresOpen,
                        onSelected: (_) =>
                            unawaited(_controller.toggleGenres()),
                      ),
                      if (state.query.facet case final facet?
                          when state.query.term.isEmpty)
                        WrappingChip.choice(
                          label: facetLabel(strings, facet),
                          selected: true,
                          tooltip: strings.facetClear,
                          onSelected: (_) =>
                              _browse(DiscoveryCategory.trending),
                        ),
                    ],
                  ),
                ),
                if (state.genresOpen)
                  for (final type in DiscoveryMediaType.values)
                    _GenreRow(
                      type: type,
                      list: state.genreLists[type],
                      selected:
                          state.query.mediaType == type &&
                              state.query.term.isEmpty
                          ? state.query.facet
                          : null,
                      margin: margin,
                      onChoose: (facet) => _browseFacet(type, facet),
                      onRetry: () => unawaited(_controller.retryGenres(type)),
                    ),
                if (state.rules case final rules?
                    when rules.any && state.query.term.isEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: margin),
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(strings.hideSwitch),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(strings.hideNote(_kinds(strings, rules))),
                          if (state.hiding && state.hiddenCount > 0)
                            Text(strings.hiddenCount(state.hiddenCount)),
                        ],
                      ),
                      value: state.hiding,
                      onChanged: (hide) => _controller.hideListed(hide: hide),
                    ),
                  ),
              ],
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight / 2,
                  ),
                  child: SingleChildScrollView(primary: false, child: header),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: refresh,
                    child: _content(context, state, grid: grid),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    DiscoverState state, {
    required bool grid,
  }) {
    final strings = SeerrLocalizations.of(context);
    final items = state.items;
    final fetchedAt = state.fetchedAt;
    final failure = state.failure;
    if (items == null &&
        failure != null &&
        !state.loading &&
        state.query.facet != null &&
        state.query.term.isEmpty &&
        isUnknownRoute(failure)) {
      return StateMessage(
        icon: Icons.info_outline,
        message: strings.shelfNotOffered,
        announce: true,
      );
    }
    return StateScaffold<DiscoverState>(
      state: items != null && fetchedAt != null
          ? ViewData(
              state,
              staleness: state.loading || failure != null
                  ? Staleness(fetchedAt: fetchedAt, failure: failure)
                  : null,
            )
          : failure != null && !state.loading
          ? ViewError(failure)
          : const ViewLoading(),
      skeleton: grid ? _gridSkeleton : null,
      onRetry: () => unawaited(_controller.refresh()),
      isEmpty: (state) => state.shown!.isEmpty && !state.hasMore,
      emptyMessage: state.query.term.isEmpty
          ? (state.filters && items!.isNotEmpty
                ? strings.hiddenAll
                : strings.browseEmpty)
          : strings.searchNone,
      emptyBuilder: (context, state, {required isStale}) {
        final term = state.query.term;
        final trending =
            term.isEmpty &&
            state.query.facet == null &&
            state.query.category == DiscoveryCategory.trending;
        final browse = isStale
            ? null
            : EmptyAction(
                icon: Icons.trending_up,
                label: strings.browseTrending,
                onPressed: () => _browse(DiscoveryCategory.trending),
              );
        if (term.isNotEmpty) {
          final none = EmptyState(
            icon: Icons.search_off,
            message: strings.searchNoneFor(term),
            actions: [
              EmptyAction(
                icon: Icons.clear,
                label: strings.searchClear,
                onPressed: () {
                  _term.clear();
                  _search();
                },
              ),
              ?browse,
            ],
          );
          final people = _peopleRail(context, state);
          if (people == null) return none;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              people,
              Expanded(child: none),
            ],
          );
        }
        final hidden = state.filters && items!.isNotEmpty;
        return EmptyState(
          icon: hidden ? Icons.visibility_off_outlined : Icons.inbox_outlined,
          message: hidden ? strings.hiddenAll : strings.browseEmpty,
          actions: [if (!trending && !hidden) ?browse],
        );
      },
      builder: (context, state, {required isStale}) => LayoutBuilder(
        key: PageStorageKey(state.listing),
        builder: (context, constraints) {
          final titles = state.shown!;
          if (grid) return _grid(context, state, titles, constraints);
          final people = _peopleRail(context, state);
          final lead = people == null ? 0 : 1;
          return ListView.builder(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 8),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: lead + titles.length + (state.hasMore ? 1 : 0),
            itemBuilder: (context, index) {
              if (people != null && index == 0) return people;
              final at = index - lead;
              return Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: screenMargin(constraints.maxWidth),
                ),
                child: at == titles.length
                    ? _more(context, state)
                    : _TitleRow(
                        scope: _scope,
                        title: titles[at],
                        read: state.reads[_refOf(titles[at])],
                        genres: state.genres[titles[at].mediaType],
                        upcoming: state.upcoming,
                      ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _gridSkeleton(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final margin = screenMargin(constraints.maxWidth);
      final shape = DiscoverGridShape.of(
        context,
        available: constraints.maxWidth - 2 * margin,
        titles: const [],
      );
      return PosterGridSkeleton(
        columns: shape.columns,
        posterWidth: shape.poster,
        extent: shape.extent,
        padding: EdgeInsets.fromLTRB(margin, 8, margin, 8),
        crossSpacing: discoverGridGap,
        mainSpacing: discoverGridGap,
      );
    },
  );

  Widget _grid(
    BuildContext context,
    DiscoverState state,
    List<DiscoveryTitle> titles,
    BoxConstraints constraints,
  ) {
    final margin = screenMargin(constraints.maxWidth);
    final shape = DiscoverGridShape.of(
      context,
      available: constraints.maxWidth - 2 * margin,
      titles: [
        for (final title in titles)
          (
            state.reads[_refOf(title)]?.title ?? title,
            state.reads[_refOf(title)]?.failure != null,
          ),
      ],
    );
    return CustomScrollView(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (_peopleRail(context, state) case final people?)
          SliverToBoxAdapter(child: people),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(margin, 8, margin, 8),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: shape.columns,
              mainAxisSpacing: discoverGridGap,
              crossAxisSpacing: discoverGridGap,
              mainAxisExtent: shape.extent,
            ),
            itemCount: titles.length,
            itemBuilder: (context, index) {
              final listed = titles[index];
              final read = state.reads[_refOf(listed)];
              final title = read?.title ?? listed;
              return DiscoverTile(
                key: ValueKey(_refOf(listed)),
                title: title,
                artwork: widget.source.artwork,
                posterWidth: shape.poster,
                below: shape.below,
                reading: read?.reading ?? false,
                sending: read?.sending ?? false,
                unread: read?.failure != null,
                onShown: () {
                  if (listed.mediaId != null) {
                    _controller.readOnce(_refOf(listed));
                  }
                },
                onTap: () => unawaited(
                  context.push<void>(
                    widget.source.discovery.detailRoute(title).location,
                  ),
                ),
              );
            },
          ),
        ),
        if (state.hasMore) SliverToBoxAdapter(child: _more(context, state)),
      ],
    );
  }

  Widget? _peopleRail(BuildContext context, DiscoverState state) {
    if (state.people.isEmpty) return null;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      child: PeopleRail(
        faces: [
          for (final person in state.people)
            PersonFace(
              name: person.name,
              knownFor: person.knownFor,
              photo: person.photo,
              artwork: widget.source.artwork,
              onOpen: () {
                FocusManager.instance.primaryFocus?.unfocus();
                unawaited(context.push<void>(person.route.location));
              },
            ),
        ],
      ),
    );
  }

  Widget _more(BuildContext context, DiscoverState state) {
    final strings = SeerrLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          if (state.moreFailure case final failure?)
            Semantics(
              liveRegion: true,
              child: Text(failureMessage(context, failure)),
            ),
          if (state.loadingMore)
            CircularProgressIndicator(
              semanticsLabel: UiLocalizations.of(context).loading,
            )
          else
            TextButton(
              onPressed: state.loading
                  ? null
                  : () => unawaited(_controller.more()),
              child: Text(strings.loadMore),
            ),
        ],
      ),
    );
  }
}

String _kinds(SeerrLocalizations strings, HideRules rules) => [
  if (rules.available) strings.hideKindAvailable,
  if (rules.requested) strings.hideKindRequested,
  if (rules.blocklisted) strings.hideKindBlocklisted,
].join(', ');

DiscoveryRef _refOf(DiscoveryTitle title) =>
    DiscoveryRef(mediaType: title.mediaType, tmdbId: title.tmdbId);

class _GenreRow extends StatelessWidget {
  const _GenreRow({
    required this.type,
    required this.list,
    required this.selected,
    required this.margin,
    required this.onChoose,
    required this.onRetry,
  });

  final DiscoveryMediaType type;

  final GenreList? list;

  final DiscoveryFacet? selected;

  final double margin;

  final void Function(DiscoveryFacet facet) onChoose;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final facets = list?.facets;
    final failure = list?.failure;
    final Widget body;
    if (failure != null) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              isUnknownRoute(failure)
                  ? strings.shelfNotOffered
                  : strings.genresUnread(failureMessage(context, failure)),
            ),
          ),
          if (!isUnknownRoute(failure))
            TextButton(
              onPressed: onRetry,
              child: Text(UiLocalizations.of(context).retry),
            ),
        ],
      );
    } else if (facets == null) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            semanticsLabel: UiLocalizations.of(context).loading,
          ),
        ),
      );
    } else if (facets.isEmpty) {
      body = Text(strings.genresNone);
    } else {
      body = LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final facet in facets)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                    child: WrappingChip.choice(
                      label: serverText(facet.name) ?? '',
                      selected: selected?.id == facet.id,
                      onSelected: (_) => onChoose(facet),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(margin, 4, margin, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            container: true,
            header: true,
            child: Text(
              type == DiscoveryMediaType.movie
                  ? strings.genresMovies
                  : strings.genresSeries,
              style: theme.textTheme.titleSmall,
            ),
          ),
          body,
        ],
      ),
    );
  }
}

class _TitleRow extends ConsumerStatefulWidget {
  const _TitleRow({
    required this.scope,
    required this.title,
    required this.read,
    required this.genres,
    required this.upcoming,
  });

  final DiscoverScope scope;

  final DiscoveryTitle title;

  final TitleRead? read;

  final Map<int, String>? genres;

  final bool upcoming;

  @override
  ConsumerState<_TitleRow> createState() => _TitleRowState();
}

class _TitleRowState extends ConsumerState<_TitleRow> {
  static const _posterWidth = 56.0;
  static const _gap = 12.0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(_TitleRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    _start();
  }

  void _start() => scheduleMicrotask(() {
    if (mounted && widget.title.mediaId != null) {
      _controller.readOnce(_refOf(widget.title));
    }
  });

  DiscoverController get _controller =>
      ref.read(discoverProvider(widget.scope).notifier);

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final source = widget.scope.source;
    final read = widget.read;
    final title = read?.title ?? widget.title;
    final reading = read?.reading ?? false;
    final sending = read?.sending ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: InkWell(
            onTap: () => unawaited(
              context.push<void>(source.discovery.detailRoute(title).location),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TitlePoster(
                    title: title,
                    artwork: source.artwork,
                    width: _posterWidth,
                  ),
                  const SizedBox(width: _gap),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title.title, style: theme.textTheme.titleMedium),
                        Text.rich(
                          titleFactsSpan(context, strings, title),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (releaseLine(
                              context,
                              strings,
                              title.releaseDate,
                              now: ref.read(discoverClockProvider)(),
                              upcoming: widget.upcoming,
                            )
                            case final release?)
                          IconLine(Icons.calendar_today_outlined, release),
                        if (title.overview case final overview?)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              overview,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        if (genreLine(title, widget.genres) case final line?)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              line,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        if (requestLook(
                              strings,
                              title.requestStatus,
                              title.availability,
                              forTitle: true,
                            )
                            case final look?)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: RequestStateChip(look),
                          )
                        else
                          IconLine(
                            availabilityIcon(title.availability),
                            availabilityLabel(strings, title.availability),
                          ),
                        if (requestLook(
                              strings,
                              title.requestStatus4k,
                              title.availability4k,
                              forTitle: true,
                            )
                            case final look?)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: RequestStateChip(look, is4k: true),
                          ),
                        if (newestRequestNote(
                              strings,
                              title.requestStatus,
                              title.availability,
                            )
                            case final note?)
                          Text(note),
                        if (newestRequestNote(
                              strings,
                              title.requestStatus4k,
                              title.availability4k,
                            )
                            case final note?)
                          Text(strings.in4k(note)),
                        if (reading || sending)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: LinearProgressIndicator(
                              semanticsLabel: sending
                                  ? strings.sending
                                  : strings.requestStatusReading,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (read?.failure case final failure?)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: _posterWidth + _gap,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.requestStatusUnread(failureMessage(context, failure)),
                ),
                TextButton(
                  onPressed: () =>
                      unawaited(_controller.read(_refOf(widget.title))),
                  child: Text(UiLocalizations.of(context).retry),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
