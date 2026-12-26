library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/destinations.dart';
import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/calendar_tiles.dart';
import '../calendar/today.dart';
import 'book_discover_rail.dart' show stateChip;
import 'discover_invitation.dart';
import 'discover_rail_view.dart'
    show DiscoverRailEmpty, DiscoverRailFailed, DiscoverRailSkeleton;
import 'discover_search_row.dart';
import 'series_discover_data.dart';

class SeriesDiscoverBody extends ConsumerWidget {
  const SeriesDiscoverBody({
    required this.instanceId,
    this.withSearch = true,
    super.key,
  });

  final String instanceId;

  final bool withSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canSearch =
        withSearch && Navigation.of(ref.watch(scopeProvider)).canSearch;
    final library = ref.watch(seriesLibraryProvider(instanceId));
    return SafeArea(
      top: false,
      child: RefreshIndicator(
        onRefresh: () async =>
            ref.invalidate(seriesLibraryProvider(instanceId)),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverList.list(
              children: [
                if (canSearch) const DiscoverSearchRow(),
                const DiscoverInvitation(),
                ..._shelves(context, ref, library),
                SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _shelves(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<Result<SeriesLibrary, ServiceFailure>> library,
  ) {
    final strings = AppLocalizations.of(context);
    void retry() => ref.invalidate(seriesLibraryProvider(instanceId));
    Widget padded(Widget child) =>
        Padding(padding: const EdgeInsets.only(top: 16), child: child);
    switch (library) {
      case AsyncData(value: Ok(:final value)):
        final now = ref.read(clockProvider)();
        final stale = value.staleSince;
        final artwork = ref
            .watch(scopeProvider)
            ?.instance(instanceId)
            ?.context
            .artwork;
        final recent = recentlyAdded(value.series);
        final returning = returningSoon(value.series, now);
        final ended = endedSeries(value.series);
        final genres = facetsOf(value.series, SeriesFacetKind.genre);
        final networks = facetsOf(value.series, SeriesFacetKind.network);
        if (value.series.isEmpty) {
          return [
            padded(
              DiscoverRailEmpty(
                title: strings.seriesDiscoverLibraryTitle,
                message: strings.seriesDiscoverEmpty,
              ),
            ),
          ];
        }
        return [
          if (stale != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                PosterRail.margin,
                16,
                PosterRail.margin,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ReadStamp(readAt: stale),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      strings.seriesLibraryOld,
                      style: CinemaText.reason(context),
                    ),
                  ),
                  TextButton(
                    onPressed: retry,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(
                        seriesFacetTarget,
                        seriesFacetTarget,
                      ),
                    ),
                    child: Text(
                      UiLocalizations.of(context).retry,
                      semanticsLabel: strings.seriesRetryLibrary,
                    ),
                  ),
                ],
              ),
            ),
          if (recent.isNotEmpty)
            padded(
              _SeriesRail(
                title: strings.seriesDiscoverRecent,
                series: recent,
                artwork: artwork,
                reasonOf: (item) => item.year?.toString(),
              ),
            ),
          if (returning.isNotEmpty)
            padded(
              _SeriesRail(
                title: strings.seriesDiscoverReturning,
                series: returning,
                artwork: artwork,
                reasonOf: (item) => formatCompactWhen(
                  context,
                  item.nextAiring!,
                  now: now,
                  withTime: false,
                ),
              ),
            ),
          if (ended.isNotEmpty)
            padded(
              _SeriesRail(
                title: strings.seriesDiscoverEnded,
                series: ended,
                artwork: artwork,
                reasonOf: (item) => item.year?.toString(),
              ),
            ),
          if (genres.isNotEmpty)
            padded(
              _FacetTiles(
                instanceId: instanceId,
                kind: SeriesFacetKind.genre,
                title: strings.seriesDiscoverGenres,
                facets: genres,
              ),
            ),
          if (networks.isNotEmpty)
            padded(
              _FacetTiles(
                instanceId: instanceId,
                kind: SeriesFacetKind.network,
                title: strings.seriesDiscoverNetworks,
                facets: networks,
              ),
            ),
        ];
      case AsyncData(value: Err(:final error)):
        return [
          padded(
            DiscoverRailFailed(
              title: strings.seriesDiscoverLibraryTitle,
              failure: error,
              onRetry: retry,
            ),
          ),
        ];
      case AsyncError():
        return [
          padded(
            DiscoverRailFailed(
              title: strings.seriesDiscoverLibraryTitle,
              failure: const MalformedResponse(),
              onRetry: retry,
            ),
          ),
        ];
      case _:
        return [
          padded(DiscoverRailSkeleton(title: strings.seriesDiscoverRecent)),
        ];
    }
  }
}

class _SeriesRail extends ConsumerWidget {
  const _SeriesRail({
    required this.title,
    required this.series,
    required this.artwork,
    required this.reasonOf,
  });

  final String title;

  final List<Series> series;

  final ArtworkLoader? artwork;

  final String? Function(Series series) reasonOf;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PosterRail(
    title: title,
    note: AppLocalizations.of(context).seriesDiscoverFromLibrary,
    itemCount: series.length,
    withReason: true,
    itemBuilder: (context, index, width) {
      final item = series[index];
      return PosterCard(
        key: ValueKey((title, item.ref)),
        kind: MediaKind.series,
        images: item.images,
        artwork: artwork,
        title: item.title,
        width: width,
        reason: reasonOf(item),
        chip: stateChip(context, item.state),
        index: index,
        count: series.length,
        onTap: () => openItem(context, ref, item.ref, item.title),
      );
    },
  );
}

class _FacetTiles extends StatelessWidget {
  const _FacetTiles({
    required this.instanceId,
    required this.kind,
    required this.title,
    required this.facets,
  });

  final String instanceId;

  final SeriesFacetKind kind;

  final String title;

  final List<SeriesFacet> facets;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final shown = facets.take(seriesFacetChipLimit).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PosterRail.margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: CinemaText.railHeading(context)),
          ),
          Text(
            strings.seriesDiscoverFromLibrary,
            style: CinemaText.reason(context),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final facet in shown)
                Semantics(
                  button: true,
                  label: strings.seriesFacetChipLabel(facet.name, facet.count),
                  excludeSemantics: true,
                  child: Material(
                    color: scheme.secondaryContainer,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: InkWell(
                      customBorder: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      onTap: () => unawaited(
                        context.push<void>(
                          serviceDiscoverFacetLocation(
                            instanceId,
                            kind.name,
                            facet.name,
                          ),
                        ),
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: seriesFacetTarget,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Text(
                            facet.name,
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(color: scheme.onSecondaryContainer),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (facets.length > shown.length)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                strings.seriesFacetsCapped(shown.length, facets.length),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
