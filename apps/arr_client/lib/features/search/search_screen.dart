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
import '../discover/discover_quick_press.dart';
import '../discover/hidden_note.dart';
import '../discover/hidden_titles_data.dart';
import '../home/open_link.dart';
import 'add_request.dart';
import 'recent_searches.dart';
import 'search_failures.dart';
import 'search_filter_row.dart';
import 'search_held.dart';
import 'search_hit.dart';
import 'search_kind_row.dart';
import 'search_layout.dart';
import 'search_notifier.dart';
import 'search_request_status.dart';
import 'search_requests.dart';
import 'search_sort.dart';
import 'search_standing.dart';
import 'search_start.dart';
import 'search_state.dart';
import 'search_tile.dart';
import 'search_wall.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({this.initialTerm, this.initialKind, super.key});

  final String? initialTerm;

  final MediaKind? initialKind;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _field = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    final term = widget.initialTerm;
    if (term != null && term.trim().isNotEmpty) {
      _field.text = term;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(searchProvider.notifier).submit(term);
      });
    }
  }

  @override
  void dispose() {
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  var _cleared = false;

  var _filter = SearchFilter.all;

  var _peopleOnly = false;

  void _clearRecents() {
    unawaited(ref.read(recentSearchesProvider.notifier).clear());
    setState(() => _cleared = true);
    _focus.requestFocus();
  }

  void _submit(String text) {
    _cleared = false;
    _filter = SearchFilter.all;
    _peopleOnly = false;
    ref.read(searchProvider.notifier).submit(text);
    unawaited(ref.read(recentSearchesProvider.notifier).remember(text));
  }

  void _pick(String term) {
    _field.text = term;
    _field.selection = TextSelection.collapsed(offset: term.length);
    _focus.requestFocus();
    _submit(term);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final scope = ref.watch(scopeProvider);
    final state = ref.watch(searchProvider);
    final notifier = ref.read(searchProvider.notifier);
    ref.listen(searchRequestsProvider, (_, _) {});
    final offered = scope == null ? const <MediaKind>[] : searchKinds(scope);
    final only = widget.initialKind;
    final kinds = only != null && _field.text == widget.initialTerm
        ? [
            for (final kind in offered)
              if (kind == only) kind,
          ]
        : offered;
    final layout = searchLayoutFor(
      ref.watch(searchLayoutProvider),
      MediaQuery.sizeOf(context).width,
    );
    final wall = layout == LibraryLayout.grid;
    final sort = ref.watch(searchSortProvider);

    final appBar = AppBar(
      title: TextField(
        controller: _field,
        focusNode: _focus,
        autofocus: true,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: strings.searchHint,
          border: InputBorder.none,
        ),
        onChanged: (text) {
          setState(() {
            _cleared = false;
            _filter = SearchFilter.all;
            _peopleOnly = false;
          });
          notifier.type(text);
        },
        onSubmitted: _submit,
      ),
      actions: [
        if (state.term.isNotEmpty && kinds.isNotEmpty)
          IconButton(
            icon: Icon(wall ? Icons.view_list_outlined : Icons.grid_view),
            tooltip: wall ? strings.searchViewList : strings.searchViewWall,
            onPressed: () => ref
                .read(searchLayoutProvider.notifier)
                .choose(wall ? LibraryLayout.list : LibraryLayout.grid),
          ),
        ListenableBuilder(
          listenable: _field,
          builder: (context, _) => _field.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: strings.searchClear,
                  onPressed: () {
                    _field.clear();
                    notifier.type('');
                    _focus.requestFocus();
                  },
                ),
        ),
      ],
    );

    if (scope == null) {
      return Scaffold(
        appBar: appBar,
        body: Center(
          child: CircularProgressIndicator(
            semanticsLabel: UiLocalizations.of(context).loading,
          ),
        ),
      );
    }
    if (kinds.isEmpty) {
      return Scaffold(
        appBar: appBar,
        body: StateMessage(icon: Icons.search_off, message: strings.notOffered),
      );
    }

    String label(MediaKind kind) => switch (kind) {
      MediaKind.movie => strings.tabMovies,
      MediaKind.series || MediaKind.episode => strings.tabSeries,
      MediaKind.artist => strings.searchArtists,
      MediaKind.album => strings.searchAlbums,
      MediaKind.track => strings.tabMusic,
      MediaKind.author => strings.searchAuthors,
      MediaKind.book => strings.tabBooks,
    };
    String tab(MediaKind kind) => state.term.isEmpty
        ? label(kind)
        : strings.searchTabCount(
            label(kind),
            filteredHits(state.of(kind), _filter).length,
          );

    bool wholeFailed(
      CapabilityKind capability,
      String id,
      Set<MediaKind> kinds,
    ) =>
        capability != CapabilityKind.lookup ||
        scope
            .providers(CapabilityKind.lookup)
            .where((entry) => entry.$1.instance.id == id)
            .every((entry) => kinds.containsAll(entry.$2.itemKinds));

    final failures = [
      for (final MapEntry(key: (capability, id), value: failed)
          in state.failures.entries)
        if (scope.instance(id) case final active?)
          (
            wholeFailed(capability, id, failed.kinds)
                ? strings.searchFailed(active.instance.name)
                : strings.searchPartFailed(
                    [for (final kind in failed.kinds) label(kind)].join(', '),
                    active.instance.name,
                  ),
            failed.failure,
          ),
    ];

    final peopleKind = kinds
        .where((kind) => kind == MediaKind.movie || kind == MediaKind.series)
        .firstOrNull;

    return DefaultTabController(
      key: ValueKey(kinds.join()),
      length: kinds.length,
      child: _TabWatch(
        onChange: () => setState(() => _peopleOnly = false),
        child: Scaffold(
          appBar: appBar,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final margin = screenMargin(constraints.maxWidth);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (kinds.length > 1)
                    TabBar(
                      isScrollable: true,
                      onTap: (_) => setState(() => _peopleOnly = false),
                      tabAlignment: TabAlignment.start,
                      tabs: [for (final kind in kinds) Tab(text: tab(kind))],
                    ),
                  _Progress(state),
                  Expanded(
                    child: state.term.isEmpty
                        ? SearchStart(
                            scope: scope,
                            hint: kinds.contains(MediaKind.series)
                                ? strings.searchStartSeriesIds
                                : kinds.contains(MediaKind.movie)
                                ? strings.searchStartMovieIds
                                : strings.searchStart,
                            onPick: _pick,
                            onClear: _clearRecents,
                            cleared: _cleared,
                          )
                        : TabBarView(
                            children: [
                              for (final kind in kinds)
                                _Results(
                                  key: PageStorageKey((state.term, kind)),
                                  state: state,
                                  kind: kind,
                                  scope: scope,
                                  margin: margin,
                                  wall: wall,
                                  filter: _filter,
                                  showPeople: kind == peopleKind,
                                  kinds: kinds,
                                  labelOf: label,
                                  sort: sort,
                                  onSort: ref
                                      .read(searchSortProvider.notifier)
                                      .choose,
                                  peopleOnly: _peopleOnly,
                                  onPeopleOnly: (on) =>
                                      setState(() => _peopleOnly = on),
                                  onFilter: (filter) =>
                                      setState(() => _filter = filter),
                                ),
                            ],
                          ),
                  ),
                  if (failures.isNotEmpty)
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: constraints.maxHeight * 0.4,
                      ),
                      child: SearchFailures(
                        failures: failures,
                        margin: margin,
                        onRetry: notifier.retry,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress(this.state);

  static const _height = 4.0;

  final SearchState state;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    if (state.isSearching) {
      return LinearProgressIndicator(
        minHeight: _height,
        semanticsLabel: strings.searching,
      );
    }
    if (state.term.isEmpty) return const SizedBox(height: _height);
    return Semantics(
      container: true,
      liveRegion: true,
      label: strings.searchResultCount(state.hits.length),
      child: const SizedBox(height: _height),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({
    required this.state,
    required this.kind,
    required this.scope,
    required this.margin,
    required this.wall,
    required this.filter,
    required this.onFilter,
    required this.showPeople,
    required this.kinds,
    required this.labelOf,
    required this.sort,
    required this.onSort,
    required this.peopleOnly,
    required this.onPeopleOnly,
    super.key,
  });

  final bool showPeople;
  final List<MediaKind> kinds;
  final String Function(MediaKind kind) labelOf;
  final SearchSort sort;
  final ValueChanged<SearchSort> onSort;
  final bool peopleOnly;
  final ValueChanged<bool> onPeopleOnly;
  final SearchState state;
  final MediaKind kind;
  final ProfileScope scope;
  final double margin;
  final bool wall;
  final SearchFilter filter;
  final ValueChanged<SearchFilter> onFilter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final requests = ref.read(searchRequestsProvider.notifier);
    final read = state.of(kind);
    final everyone = _faces(context, ref);
    final onlyPeople = peopleOnly && everyone.isNotEmpty;
    final faces = showPeople || onlyPeople ? everyone : const <PersonFace>[];
    final people = faces.isEmpty
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 16),
            child: PeopleRail(faces: faces),
          );
    final kindRow = SearchKindRow(
      choices: [
        for (final other in kinds)
          if (state.of(other).isNotEmpty)
            (
              id: other,
              label: strings.searchTabCount(
                labelOf(other),
                filteredHits(state.of(other), filter).length,
              ),
              selected: !onlyPeople && other == kind,
              onSelected: () {
                onPeopleOnly(false);
                DefaultTabController.of(context)
                    .animateTo(kinds.indexOf(other));
              },
            ),
        if (everyone.isNotEmpty)
          (
            id: 'people',
            label: strings.searchKindPeople(
              math.min(everyone.length, peopleShown),
            ),
            selected: onlyPeople,
            onSelected: () => onPeopleOnly(true),
          ),
      ],
    );
    if (read.isEmpty && !onlyPeople) {
      if (state.pending.values.any((kinds) => kinds.contains(kind))) {
        return const SizedBox.shrink();
      }
      final failed = state.failures.values.any(
        (failed) => failed.kinds.contains(kind),
      );
      final explained = _answeredEmpty();
      final none = SearchNoResult(
        scope: scope,
        message: [
          failed
              ? strings.searchNothingFromRest(state.term)
              : kind == MediaKind.series
              ? strings.searchNothingTvdb(state.term)
              : strings.searchNothing(state.term),
          ...{for (final lookup in explained) lookup.emptyAnswerNote(context)},
        ].join('\n\n'),
        action: explained.isEmpty
            ? null
            : TextButton.icon(
                icon: const Icon(Icons.open_in_new),
                label: Text(strings.lookupHelp),
                onPressed: () =>
                    unawaited(openWebPage(context, explained.first.helpPage)),
              ),
      );
      if (people == null) return none;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          people,
          Expanded(child: none),
        ],
      );
    }
    final services = scope.providers(CapabilityKind.discovery);
    final hidden = ref.watch(hiddenTitlesProvider.select((s) => s.titles));
    final hits = sortedHits(filteredHits(read, filter), sort);
    List<(ActiveInstance, DiscoveryProvider, DiscoveryTitle)> foundOf(
      SearchHit hit,
    ) => [
      for (final (active, discovery) in services)
        if (hit.discovered[active.instance.id] case final title?)
          (active, discovery, title),
    ];
    return LayoutBuilder(
      builder: (context, constraints) => CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          if (people != null) SliverToBoxAdapter(child: people),
          SliverToBoxAdapter(child: kindRow),
          if (!onlyPeople) ...[
            SliverToBoxAdapter(
              child: SearchFilterRow(
                sort: sort,
                onSort: onSort,
                hits: read,
                selected: filter,
                onSelected: onFilter,
                margin: margin,
              ),
            ),
            if (hits.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(margin),
                  child: Column(
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          strings.searchFilterNoMatch,
                          style: Theme.of(context).textTheme.bodyLarge,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => onFilter(SearchFilter.all),
                        child: Text(strings.searchFilterShowAll),
                      ),
                    ],
                  ),
                ),
              )
            else if (wall)
              SearchWallSliver(
                hits: hits,
                scope: scope,
                margin: margin,
                screenWidth: constraints.maxWidth,
                available: constraints.maxWidth - 2 * margin,
                onOpen: (hit) => _open(
                  context,
                  ref,
                  requests,
                  hit,
                  foundOf(hit).firstOrNull,
                ),
                pressOf: (cell, hit, held) {
                  final found = foundOf(hit).firstOrNull;
                  if (found == null) return null;
                  final (active, _, title) = found;
                  return discoverQuickPress(
                    cell,
                    ref,
                    instanceId: active.instance.id,
                    title: title,
                    artwork: active.context.artwork,
                    reason: null,
                    held: held,
                    onOpen: () async =>
                        _open(cell, ref, requests, hit, found)?.call(),
                    onRequested: () {},
                  );
                },
              )
            else
              SliverList.builder(
                itemCount: hits.length,
                itemBuilder: (context, index) {
                  final hit = hits[index];
                  final found = foundOf(hit);
                  return _HitTile(
                    hit: hit,
                    scope: scope,
                    margin: margin,
                    onTap: _open(
                      context,
                      ref,
                      requests,
                      hit,
                      found.firstOrNull,
                    ),
                    requests: [
                      if (_hiddenOf(hidden, hit) case final type?)
                        HiddenNote(
                          key: ValueKey((
                            'hidden',
                            type,
                            hit.externalIds.tmdbId,
                          )),
                          mediaType: type,
                          tmdbId: hit.externalIds.tmdbId!,
                          title: hit.title,
                        ),
                      for (final (at, (active, discovery, title))
                          in found.indexed)
                        SearchRequestStatus(
                          key: ValueKey(active.instance.id),
                          instance: active,
                          discovery: discovery,
                          found: title,
                          showsName: services.length > 1,
                          offersDetails: hit.canAdd || at > 0,
                        ),
                    ],
                  );
                },
              ),
          ],
        ],
      ),
    );
  }

  DiscoveryMediaType? _hiddenOf(List<HiddenTitle> hidden, SearchHit hit) {
    final tmdb = hit.externalIds.tmdbId;
    final type = switch (hit.kind) {
      MediaKind.movie => DiscoveryMediaType.movie,
      MediaKind.series => DiscoveryMediaType.series,
      _ => null,
    };
    if (tmdb == null || type == null) return null;
    return isHidden(hidden, type, tmdb) ? type : null;
  }

  List<PersonFace> _faces(BuildContext context, WidgetRef ref) => [
    for (final person in state.people)
      PersonFace(
        name: person.name,
        knownFor: person.knownFor,
        photo: person.photo,
        artwork: scope.instance(person.route.instanceId)?.context.artwork,
        onOpen: () {
          FocusManager.instance.primaryFocus?.unfocus();
          unawaited(context.push<void>(person.route.location));
        },
      ),
  ];

  List<ExplainedLookup> _answeredEmpty() => [
    for (final (active, lookup) in scope.providers(CapabilityKind.lookup))
      if (lookup case final ExplainedLookup explained
          when explained.itemKinds.contains(kind) &&
              !state.failures.containsKey((
                CapabilityKind.lookup,
                active.instance.id,
              )) &&
              !state.hits.any(
                (hit) => hit.sourceByInstance.containsKey(active.instance.id),
              ))
        explained,
  ];

  VoidCallback? _open(
    BuildContext context,
    WidgetRef ref,
    SearchRequests requests,
    SearchHit hit,
    (ActiveInstance, DiscoveryProvider, DiscoveryTitle)? found,
  ) {
    void remember() => unawaited(
      ref.read(recentSearchesProvider.notifier).remember(state.term),
    );
    if (hit.canAdd) {
      return () {
        remember();
        FocusManager.instance.primaryFocus?.unfocus();
        unawaited(
          context.push<void>(
            addLocation,
            extra: AddRequest(
              hit.candidate,
              artworkInstanceId: hit.artworkInstanceId,
            ),
          ),
        );
      };
    }
    if (found == null) return null;
    final (_, discovery, title) = found;
    return () {
      remember();
      unawaited(
        openRequestScreen(
          context,
          requests,
          discovery.detailRoute(title).location,
          (
            discovery,
            DiscoveryRef(mediaType: title.mediaType, tmdbId: title.tmdbId),
          ),
        ),
      );
    };
  }
}

class _HitTile extends ConsumerWidget {
  const _HitTile({
    required this.hit,
    required this.scope,
    required this.margin,
    required this.onTap,
    required this.requests,
  });

  final SearchHit hit;
  final ProfileScope scope;
  final double margin;
  final VoidCallback? onTap;
  final List<Widget> requests;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final held = {for (final item in hit.existingRefs) item.instanceId: item};
    return SearchTile(
      hit: hit,
      margin: margin,
      libraries: [
        for (final active in scope.instances)
          if (held[active.instance.id] case final item?)
            HeldLine(
              name: active.instance.name,
              held: heldOf(ref.watch(heldStateProvider(item))),
            ),
      ],
      onTap: onTap,
      requests: requests,
    );
  }
}

class _TabWatch extends StatefulWidget {
  const _TabWatch({required this.onChange, required this.child});

  final VoidCallback onChange;

  final Widget child;

  @override
  State<_TabWatch> createState() => _TabWatchState();
}

class _TabWatchState extends State<_TabWatch> {
  TabController? _controller;
  var _index = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = DefaultTabController.of(context);
    if (controller == _controller) return;
    _controller?.removeListener(_changed);
    _controller = controller..addListener(_changed);
    _index = controller.index;
  }

  void _changed() {
    final index = _controller?.index ?? 0;
    if (index == _index) return;
    _index = index;
    widget.onChange();
  }

  @override
  void dispose() {
    _controller?.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
