library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../home/dashboard/dashboard_card.dart';
import '../home/home_section.dart';
import '../search/add_request.dart';
import 'book_discover_page.dart';
import 'discover_card.dart';
import 'discover_data.dart';
import 'discover_facets.dart';
import 'music_discover_page.dart';

class DiscoverPage extends ConsumerWidget {
  const DiscoverPage({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final music = ref.watch(
      scopeProvider.select(
        (scope) =>
            scope?.instance(instanceId)?.module.descriptor.category ==
            ModuleCategory.music,
      ),
    );
    if (music) return MusicDiscoverPage(instanceId: instanceId);
    final strings = AppLocalizations.of(context);
    final books = ref.watch(
      scopeProvider.select(
        (scope) =>
            scope?.instance(instanceId)?.module.descriptor.category ==
            ModuleCategory.books,
      ),
    );
    if (books) return BookDiscoverPage(instanceId: instanceId);
    final mediaType = ref.watch(
      scopeProvider.select(
        (scope) =>
            scope?.instance(instanceId)?.module.descriptor.category ==
                ModuleCategory.movies
            ? DiscoveryMediaType.movie
            : DiscoveryMediaType.series,
      ),
    );
    final movies = mediaType == DiscoveryMediaType.movie;
    final source = ref.watch(discoverySourceProvider(mediaType));
    final libraryKey = (instanceId, mediaType);
    final library = ref.watch(discoverLibraryProvider(libraryKey));

    void refresh() {
      ref
        ..invalidate(discoverShelfProvider)
        ..invalidate(discoverFacetsProvider)
        ..invalidate(discoverLibraryProvider(libraryKey));
    }

    final Widget body;
    if (source == null) {
      body = StateMessage(
        icon: Icons.explore_off_outlined,
        message: movies
            ? strings.discoverNoSourceMovies
            : strings.discoverNoSource,
      );
    } else {
      body = switch (library.value) {
        Ok(:final value) => _Shelves(
          instanceId: instanceId,
          mediaType: mediaType,
          source: source,
          library: value,
          onRefresh: () async => refresh(),
        ),
        Err() => _failed(context, strings, movies, refresh),
        null when library.hasError => _failed(
          context,
          strings,
          movies,
          refresh,
        ),
        null => Center(
          child: CircularProgressIndicator(
            semanticsLabel: UiLocalizations.of(context).loading,
          ),
        ),
      };
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(movies ? strings.discoverMovies : strings.discoverShows),
        actions: [
          if (source != null)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: strings.homeRefresh,
              onPressed: refresh,
            ),
        ],
      ),
      body: body,
    );
  }
}

Widget _failed(
  BuildContext context,
  AppLocalizations strings,
  bool movies,
  VoidCallback retry,
) => StateMessage(
  icon: Icons.error_outline,
  message: movies
      ? strings.discoverLibraryFailedMovies
      : strings.discoverLibraryFailed,
  action: TextButton(
    onPressed: retry,
    child: Text(UiLocalizations.of(context).retry),
  ),
);

class _Shelves extends StatefulWidget {
  const _Shelves({
    required this.instanceId,
    required this.mediaType,
    required this.source,
    required this.library,
    required this.onRefresh,
  });

  final String instanceId;
  final DiscoveryMediaType mediaType;
  final DiscoverySource source;
  final DiscoverLibrary library;
  final Future<void> Function() onRefresh;

  @override
  State<_Shelves> createState() => _ShelvesState();
}

class _ShelvesState extends State<_Shelves> {
  DiscoveryFacet? _facet;

  void _pick(DiscoveryFacet facet) =>
      setState(() => _facet = _facet == facet ? null : facet);

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    final facet = _facet;
    final specs = [
      if (facet != null)
        DiscoveryShelfSpec(
          id: 'facet-${facet.kind.name}-${facet.id}',
          kind: DiscoveryShelfKind.facet,
          facet: facet,
        ),
      ...source.shelves(widget.library.seeds),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
        return ListTileTheme.merge(
          contentPadding: EdgeInsets.symmetric(horizontal: margin),
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverSafeArea(
                  sliver: SliverList.builder(
                    itemCount: specs.length + 1,
                    itemBuilder: (context, index) => index == 0
                        ? DiscoverFacetBar(
                            source: source,
                            mediaType: widget.mediaType,
                            selected: facet,
                            onPick: _pick,
                          )
                        : ShelfView(
                            key: ValueKey(specs[index - 1].id),
                            instanceId: widget.instanceId,
                            mediaType: widget.mediaType,
                            source: source,
                            spec: specs[index - 1],
                            holdings: widget.library.holdings,
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

String shelfTitle(AppLocalizations strings, DiscoveryShelfSpec spec) =>
    switch (spec.kind) {
      DiscoveryShelfKind.facet => spec.facet?.name ?? '',
      DiscoveryShelfKind.missedIt => strings.discoverMissedIt,
      DiscoveryShelfKind.upcoming => strings.discoverUpcoming,
      DiscoveryShelfKind.becauseYouHave ||
      DiscoveryShelfKind.becauseYouWatched => strings.discoverBecauseYouHave,
    };

String shelfNote(
  AppLocalizations strings,
  DiscoveryShelfSpec spec, {
  bool movies = false,
}) => switch (spec.kind) {
  DiscoveryShelfKind.facet =>
    movies
        ? strings.discoverFacetShelfNoteMovies(spec.facet?.name ?? '')
        : strings.discoverFacetShelfNote(spec.facet?.name ?? ''),
  DiscoveryShelfKind.missedIt =>
    movies ? strings.discoverMissedItNoteMovies : strings.discoverMissedItNote,
  DiscoveryShelfKind.upcoming =>
    movies ? strings.discoverUpcomingNoteMovies : strings.discoverUpcomingNote,
  DiscoveryShelfKind.becauseYouHave || DiscoveryShelfKind.becauseYouWatched =>
    movies
        ? strings.discoverBecauseYouHaveNoteMovies
        : strings.discoverBecauseYouHaveNote,
};

const _loadingHeight = 280.0;

class ShelfView extends ConsumerWidget {
  const ShelfView({
    required this.instanceId,
    required this.mediaType,
    required this.source,
    required this.spec,
    required this.holdings,
    super.key,
  });

  final String instanceId;
  final DiscoveryMediaType mediaType;
  final DiscoverySource source;
  final DiscoveryShelfSpec spec;
  final DiscoveryHoldings holdings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final key = (source, spec);
    final answer = ref.watch(discoverShelfProvider(key));
    final title = shelfTitle(strings, spec);
    final Widget content;
    switch (answer) {
      case AsyncData(value: Ok(:final value)):
        final shown = notHeld(value, holdings);
        content = shown.isEmpty
            ? HomeNote(
                value.isEmpty
                    ? strings.discoverShelfEmpty
                    : strings.discoverShelfAllHeld,
              )
            : DashboardRail(
                children: [
                  for (final entry in shown)
                    _Entry(
                      key: ValueKey(entry.tmdbId),
                      instanceId: instanceId,
                      source: source,
                      entry: entry,
                      onRequested: () =>
                          ref.invalidate(discoverShelfProvider(key)),
                    ),
                ],
              );
      case AsyncData(value: Err(:final error)):
        content = _ShelfNotice(
          shelf: title,
          failure: error,
          onRetry: () => ref.invalidate(discoverShelfProvider(key)),
        );
      case AsyncError():
        content = _ShelfNotice(
          shelf: title,
          failure: const MalformedResponse(),
          onRetry: () => ref.invalidate(discoverShelfProvider(key)),
        );
      case _:
        final margin =
            ListTileTheme.of(context).contentPadding ?? EdgeInsets.zero;
        content = SizedBox(
          height: _loadingHeight,
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: margin.add(const EdgeInsets.symmetric(vertical: 8)),
              child: LinearProgressIndicator(
                semanticsLabel: strings.discoverLoadingShelf(title),
              ),
            ),
          ),
        );
    }
    final margin = ListTileTheme.of(context).contentPadding ?? EdgeInsets.zero;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: margin.add(const EdgeInsets.only(top: 16, bottom: 4)),
          child: Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
        ),
        Padding(
          padding: margin.add(const EdgeInsets.only(bottom: 8)),
          child: Text(
            shelfNote(
              strings,
              spec,
              movies: mediaType == DiscoveryMediaType.movie,
            ),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        content,
      ],
    );
  }
}

class _ShelfNotice extends StatelessWidget {
  const _ShelfNotice({
    required this.shelf,
    required this.failure,
    required this.onRetry,
  });

  final String shelf;
  final ServiceFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final margin = ListTileTheme.of(context).contentPadding ?? EdgeInsets.zero;
    return Padding(
      padding: margin.add(const EdgeInsets.symmetric(vertical: 4)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(failureMessage(context, failure)),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(
              UiLocalizations.of(context).retry,
              semanticsLabel: AppLocalizations.of(context)
                  .discoverRetryShelf(shelf),
            ),
          ),
        ],
      ),
    );
  }
}

class _Entry extends ConsumerStatefulWidget {
  const _Entry({
    required this.instanceId,
    required this.source,
    required this.entry,
    required this.onRequested,
    super.key,
  });

  final String instanceId;
  final DiscoverySource source;
  final DiscoveryEntry entry;
  final VoidCallback onRequested;

  @override
  ConsumerState<_Entry> createState() => _EntryState();
}

class _EntryState extends ConsumerState<_Entry> {
  var _adding = false;

  void _refreshLibrary() {
    if (!mounted) return;
    ref.invalidate(
      discoverLibraryProvider((widget.instanceId, widget.entry.mediaType)),
    );
  }

  Future<void> _add() async {
    final strings = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final lookup = ref
        .read(scopeProvider)
        ?.instance(widget.instanceId)
        ?.capability(CapabilityKind.lookup);
    if (lookup == null) return;
    setState(() => _adding = true);
    final found = await findForAdd(lookup, widget.entry);
    if (!mounted) return;
    setState(() => _adding = false);
    switch (found) {
      case AddFound(:final candidate):
        await router.push<void>(
          addLocation,
          extra: AddRequest(candidate, artworkInstanceId: widget.instanceId),
        );
        _refreshLibrary();
      case AddAmbiguous(:final term):
        await router.push<void>(searchTermLocation(term));
        _refreshLibrary();
      case AddMissing(:final failure):
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              failure is NotFound
                  ? (widget.entry.mediaType == DiscoveryMediaType.movie
                        ? strings.discoverLookupNotFoundRadarr(
                            widget.entry.title,
                          )
                        : strings.discoverLookupNotFound(widget.entry.title))
                  : failureMessage(context, failure),
            ),
          ),
        );
    }
  }

  Future<void> _request(String location) async {
    await context.push<void>(location);
    if (mounted) widget.onRequested();
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.source.detailRoute(widget.entry);
    final request = widget.source.requestRoute(widget.entry);
    return DiscoverCard(
      entry: widget.entry,
      artworkInstanceId: widget.source.instanceId,
      adding: _adding,
      onOpen: route == null
          ? null
          : () => unawaited(context.push<void>(route.location)),
      onAdd: () => unawaited(_add()),
      onRequest: request == null
          ? null
          : () => unawaited(_request(request.location)),
    );
  }
}
