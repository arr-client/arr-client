library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'discover_rails_data.dart';

const facetTileColors = [
  Color(0xFF9C2F4E),
  Color(0xFF1F6F8B),
  Color(0xFF5B3FA0),
  Color(0xFF2E7D4F),
  Color(0xFFB5531C),
  Color(0xFF2F5DA8),
  Color(0xFF7A4B1E),
  Color(0xFF8A3B8F),
];

const facetTileText = Color(0xFFFFFFFF);

Color facetTileColor(DiscoveryFacet facet) =>
    facetTileColors[(facet.id.abs() + facet.kind.index) %
        facetTileColors.length];

IconData _iconOf(DiscoveryFacetKind kind) => switch (kind) {
  DiscoveryFacetKind.genre => Icons.theater_comedy_outlined,
  DiscoveryFacetKind.network => Icons.live_tv,
  DiscoveryFacetKind.studio => Icons.movie_creation_outlined,
};

class DiscoverGenres extends ConsumerWidget {
  const DiscoverGenres({
    required this.instanceId,
    required this.provider,
    required this.mediaType,
    super.key,
  });

  final String instanceId;

  final DiscoveryProvider provider;

  final DiscoveryMediaType mediaType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final key = (instanceId, mediaType);
    final answer = ref.watch(discoverGenresProvider(key));
    final title = mediaType == DiscoveryMediaType.movie
        ? strings.discoverGenresMovies
        : strings.discoverGenresSeries;
    return switch (answer) {
      AsyncData(value: Ok(:final value)) =>
        value.isEmpty
            ? const SizedBox.shrink()
            : FacetTiles(
                title: title,
                facets: value,
                onOpen: (facet) => unawaited(
                  context.push<void>(
                    provider.facetRoute(mediaType, facet).location,
                  ),
                ),
              ),
      AsyncData(value: Err()) || AsyncError() => _GenresFailed(
        title: title,
        onRetry: () => ref.invalidate(discoverGenresProvider(key)),
      ),
      _ => _GenresLoading(title: title),
    };
  }
}

class DiscoverOwnFacets extends StatelessWidget {
  const DiscoverOwnFacets({
    required this.provider,
    required this.mediaType,
    required this.title,
    required this.facets,
    super.key,
  });

  final DiscoveryProvider provider;

  final DiscoveryMediaType mediaType;

  final String title;

  final List<DiscoveryFacet> facets;

  @override
  Widget build(BuildContext context) => FacetTiles(
    title: title,
    facets: facets,
    onOpen: (facet) => unawaited(
      context.push<void>(provider.facetRoute(mediaType, facet).location),
    ),
  );
}

class FacetTiles extends StatelessWidget {
  const FacetTiles({
    required this.title,
    required this.facets,
    required this.onOpen,
    super.key,
  });

  final String title;

  final List<DiscoveryFacet> facets;

  final ValueChanged<DiscoveryFacet> onOpen;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      pageMargin(context),
      SectionSpacing.betweenSections,
      pageMargin(context),
      0,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: CinemaText.railHeading(context)),
        ),
        const SizedBox(height: 8),
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: title,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final facet in facets)
                FacetTile(facet: facet, onTap: () => onOpen(facet)),
            ],
          ),
        ),
      ],
    ),
  );
}

class FacetTile extends StatelessWidget {
  const FacetTile({required this.facet, required this.onTap, super.key});

  final DiscoveryFacet facet;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final style = Theme.of(context).textTheme.titleSmall
        ?.copyWith(color: facetTileText, fontWeight: FontWeight.w600);
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: 48,
        minWidth: 48,
        maxWidth: width - 2 * screenMargin(width),
      ),
      child: Material(
        color: facetTileColor(facet),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_iconOf(facet.kind), size: 18, color: facetTileText),
                const SizedBox(width: 8),
                Flexible(child: Text(facet.name, style: style)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GenresLoading extends StatelessWidget {
  const _GenresLoading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      pageMargin(context),
      SectionSpacing.betweenSections,
      pageMargin(context),
      0,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: CinemaText.railHeading(context)),
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          semanticsLabel: AppLocalizations.of(context)
              .discoverLoadingShelf(title),
        ),
      ],
    ),
  );
}

class _GenresFailed extends StatelessWidget {
  const _GenresFailed({required this.title, required this.onRetry});

  final String title;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        pageMargin(context),
        SectionSpacing.betweenSections,
        pageMargin(context),
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: CinemaText.railHeading(context)),
          ),
          const SizedBox(height: 4),
          Semantics(
            liveRegion: true,
            child: Text(
              strings.discoverFacetsFailed,
              style: CinemaText.reason(context),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(
              UiLocalizations.of(context).retry,
              semanticsLabel: strings.discoverRetryShelf(title),
            ),
          ),
        ],
      ),
    );
  }
}
