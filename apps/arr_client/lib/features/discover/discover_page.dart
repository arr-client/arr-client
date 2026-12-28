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
import '../search/add_request.dart';
import 'book_discover_page.dart';
import 'discover_data.dart';
import 'discover_facets.dart';
import 'discover_rail_view.dart'
    show DiscoverRailEmpty, DiscoverRailFailed, DiscoverRailSkeleton;
import 'import_list_data.dart';
import 'import_list_view.dart';
import 'music_discover_page.dart';
import 'series_discover_view.dart';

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
    final importLists =
        movies &&
        ref.watch(
          scopeProvider.select(
            (scope) => offersImportListMovies(scope, instanceId),
          ),
        );
    final source = ref.watch(discoverySourceProvider(mediaType));
    final libraryKey = (instanceId, mediaType);
    final library = ref.watch(discoverLibraryProvider(libraryKey));

    void refresh() {
      ref
        ..invalidate(discoverShelfProvider)
        ..invalidate(discoverFacetsProvider)
        ..invalidate(discoverLibraryProvider(libraryKey));
      if (importLists) {
        unawaited(
          ref.read(importListRailProvider(instanceId).notifier).reload(),
        );
      }
    }

    final Widget body;
    if (source == null && importLists) {
      body = _ImportListsOnly(
        instanceId: instanceId,
        onRefresh: () async => refresh(),
      );
    } else if (source == null && !movies) {
      body = SeriesDiscoverBody(instanceId: instanceId, withSearch: false);
    } else if (source == null) {
      body = StateMessage(
        icon: Icons.explore_off_outlined,
        message: strings.discoverNoSourceMovies,
      );
    } else {
      body = switch (library.value) {
        Ok(:final value) => _Shelves(
          instanceId: instanceId,
          mediaType: mediaType,
          source: source,
          library: value,
          importLists: importLists,
          onRefresh: () async => refresh(),
        ),
        Err() => _failed(context, strings, movies, refresh),
        null when library.hasError => _failed(
          context,
          strings,
          movies,
          refresh,
        ),
        null => const LoadingSkeleton(
          child: SingleChildScrollView(
            physics: NeverScrollableScrollPhysics(),
            padding: EdgeInsets.only(top: 16),
            child: Column(
              children: [
                PosterRailSkeleton(),
                SizedBox(height: SectionSpacing.betweenSections),
                PosterRailSkeleton(),
                SizedBox(height: SectionSpacing.betweenSections),
                PosterRailSkeleton(),
              ],
            ),
          ),
        ),
      };
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(movies ? strings.discoverMovies : strings.discoverShows),
        actions: [
          if (source != null || importLists)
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

class _ImportListsOnly extends StatelessWidget {
  const _ImportListsOnly({required this.instanceId, required this.onRefresh});

  final String instanceId;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => RefreshIndicator(
      onRefresh: onRefresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverSafeArea(
            sliver: SliverToBoxAdapter(
              child: ImportListMoviesRail(instanceId: instanceId),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Shelves extends StatefulWidget {
  const _Shelves({
    required this.instanceId,
    required this.mediaType,
    required this.source,
    required this.library,
    required this.importLists,
    required this.onRefresh,
  });

  final String instanceId;
  final DiscoveryMediaType mediaType;
  final DiscoverySource source;
  final DiscoverLibrary library;
  final bool importLists;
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
    final lead = widget.importLists ? 1 : 0;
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
                    itemCount: specs.length + 1 + lead,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return DiscoverFacetBar(
                          source: source,
                          mediaType: widget.mediaType,
                          selected: facet,
                          onPick: _pick,
                        );
                      }
                      if (lead == 1 && index == 1) {
                        return ImportListMoviesRail(
                          instanceId: widget.instanceId,
                        );
                      }
                      final spec = specs[index - 1 - lead];
                      return ShelfView(
                        key: ValueKey(spec.id),
                        instanceId: widget.instanceId,
                        mediaType: widget.mediaType,
                        source: source,
                        spec: spec,
                        holdings: widget.library.holdings,
                      );
                    },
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

const shelfButtonHeight = 48.0;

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
    final note = shelfNote(
      strings,
      spec,
      movies: mediaType == DiscoveryMediaType.movie,
    );
    void retry() => ref.invalidate(discoverShelfProvider(key));
    final Widget content;
    switch (answer) {
      case AsyncData(value: Ok(:final value)):
        final shown = notHeld(value, holdings);
        if (shown.isEmpty) {
          content = DiscoverRailEmpty(
            title: title,
            note: note,
            message: value.isEmpty
                ? strings.discoverShelfEmpty
                : strings.discoverShelfAllHeld,
          );
        } else {
          final artwork = ref
              .watch(scopeProvider)
              ?.instance(source.instanceId)
              ?.context
              .artwork;
          final withRequest = shown.any(
            (entry) => source.requestRoute(entry) != null,
          );
          content = PosterRail(
            title: title,
            itemCount: shown.length,
            withReason: true,
            note: note,
            extraHeight:
                (PosterCard.gap + shelfButtonHeight) * (withRequest ? 2 : 1),
            itemBuilder: (context, index, width) => _Entry(
              key: ValueKey(shown[index].tmdbId),
              instanceId: instanceId,
              source: source,
              entry: shown[index],
              width: width,
              artwork: artwork,
              index: index,
              count: shown.length,
              onRequested: retry,
            ),
          );
        }
      case AsyncData(value: Err(:final error)):
        content = DiscoverRailFailed(
          title: title,
          note: note,
          failure: error,
          onRetry: retry,
        );
      case AsyncError():
        content = DiscoverRailFailed(
          title: title,
          note: note,
          failure: const MalformedResponse(),
          onRetry: retry,
        );
      case _:
        content = DiscoverRailSkeleton(title: title, note: note);
    }
    return Padding(padding: const EdgeInsets.only(top: 16), child: content);
  }
}

class _Entry extends ConsumerStatefulWidget {
  const _Entry({
    required this.instanceId,
    required this.source,
    required this.entry,
    required this.width,
    required this.artwork,
    required this.index,
    required this.count,
    required this.onRequested,
    super.key,
  });

  final String instanceId;
  final DiscoverySource source;
  final DiscoveryEntry entry;
  final double width;
  final ArtworkLoader? artwork;
  final int index;
  final int count;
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
    final strings = AppLocalizations.of(context);
    final entry = widget.entry;
    final route = widget.source.detailRoute(entry);
    final request = widget.source.requestRoute(entry);
    final movie = entry.mediaType == DiscoveryMediaType.movie;
    final reason = entry.becauseOf.isNotEmpty
        ? strings.discoverBecause(entry.becauseOf.join(', '))
        : entry.year?.toString();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PosterCard(
          kind: movie ? MediaKind.movie : MediaKind.series,
          images: [?entry.poster],
          artwork: widget.artwork,
          heroTag: ('title-poster', entry.mediaType, entry.tmdbId),
          title: entry.title,
          width: widget.width,
          reason: reason,
          rating: entry.rating,
          hint: strings.discoverNotInLibrary,
          chip: entry.requested
              ? PosterChip(
                  icon: Icons.hourglass_top,
                  label: strings.discoverRequested,
                )
              : null,
          index: widget.index,
          count: widget.count,
          onTap: route == null
              ? null
              : () => unawaited(context.push<void>(route.location)),
        ),
        if (request != null) ...[
          const SizedBox(height: PosterCard.gap),
          SizedBox(
            width: widget.width,
            height: shelfButtonHeight,
            child: Semantics(
              button: true,
              label: strings.discoverRequestLabel(entry.title),
              excludeSemantics: true,
              onTap: () => unawaited(_request(request.location)),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, shelfButtonHeight),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                onPressed: () => unawaited(_request(request.location)),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(strings.discoverRequest, maxLines: 1),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: PosterCard.gap),
        SizedBox(
          width: widget.width,
          height: shelfButtonHeight,
          child: Semantics(
            button: true,
            enabled: !_adding,
            label: _adding
                ? (movie
                      ? strings.discoverLookingUpLabelRadarr(entry.title)
                      : strings.discoverLookingUpLabel(entry.title))
                : strings.discoverAddLabel(entry.title),
            excludeSemantics: true,
            onTap: _adding ? null : () => unawaited(_add()),
            child: FilledButton.tonal(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, shelfButtonHeight),
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              onPressed: _adding ? null : () => unawaited(_add()),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _adding ? strings.discoverLookingUp : strings.discoverAdd,
                  maxLines: 1,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
