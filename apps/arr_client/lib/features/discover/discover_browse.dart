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
import 'discover_because_data.dart';
import 'discover_because_rail.dart';
import 'discover_facet_tiles.dart';
import 'discover_rail_view.dart';
import 'discover_rails_data.dart';
import 'discover_waiting.dart';
import 'library_discover_tab.dart';

class DiscoverBrowse extends ConsumerWidget {
  const DiscoverBrowse({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(scopeProvider);
    final sources = scope == null
        ? const <(ActiveInstance, DiscoveryProvider)>[]
        : scope.providers(CapabilityKind.discovery);
    if (sources.isEmpty) {
      final music = musicDiscoverInstanceId(scope);
      final movies = movieImportListInstanceId(scope);
      final books = bookDiscoverInstanceId(scope);
      if (music != null || movies != null || books != null) {
        return LibraryDiscoverTab(
          key: ValueKey((movies, music, books)),
          moviesId: movies,
          musicId: music,
          booksId: books,
        );
      }
      return StateMessage(
        icon: Icons.explore_off_outlined,
        message: AppLocalizations.of(context).discoverTabNoSource,
      );
    }
    final (first, provider) = sources.first;
    final instanceId = first.instance.id;
    final others = sources.skip(1).toList();
    final approvals = [
      for (final (active, _) in scope!.providers(CapabilityKind.request))
        active.instance.id,
    ];
    final canSearch = Navigation.of(scope).canSearch;
    final sections = <Widget>[
      if (canSearch) const _SearchRow(),
      for (final id in approvals) WaitingApprovalLine(instanceId: id),
      for (final category in discoverRailCategories) ...[
        DiscoverCategoryRail(
          key: ValueKey((instanceId, category)),
          instanceId: instanceId,
          provider: provider,
          category: category,
        ),
        if (category == discoverRailCategories.first)
          for (final (libraryId, mediaType) in becauseLibraries(scope))
            DiscoverBecauseRail(
              key: ValueKey((instanceId, libraryId, mediaType)),
              discoveryId: instanceId,
              libraryId: libraryId,
              mediaType: mediaType,
              provider: provider,
            ),
      ],
      DiscoverGenres(
        instanceId: instanceId,
        provider: provider,
        mediaType: DiscoveryMediaType.movie,
      ),
      DiscoverGenres(
        instanceId: instanceId,
        provider: provider,
        mediaType: DiscoveryMediaType.series,
      ),
      DiscoverOwnFacets(
        provider: provider,
        mediaType: DiscoveryMediaType.movie,
        title: AppLocalizations.of(context).discoverStudios,
        facets: knownStudios,
      ),
      DiscoverOwnFacets(
        provider: provider,
        mediaType: DiscoveryMediaType.series,
        title: AppLocalizations.of(context).discoverNetworks,
        facets: knownNetworks,
      ),
      if (others.isNotEmpty) _OtherServers(others: others),
    ];
    return SafeArea(
      top: false,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.read(discoverReloadProvider.notifier).again();
          ref.invalidate(discoverGenresProvider);
          for (final id in approvals) {
            unawaited(reloadWaiting(ref, id));
          }
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverList.builder(
              itemCount: sections.length,
              itemBuilder: (context, index) => sections[index],
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 24 + MediaQuery.paddingOf(context).bottom,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow();

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final cinema = CinemaColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        PosterRail.margin,
        8,
        PosterRail.margin,
        0,
      ),
      child: Semantics(
        container: true,
        button: true,
        label: strings.discoverSearchLabel,
        excludeSemantics: true,
        onTap: () => unawaited(context.push<void>(searchLocation)),
        child: Material(
          color: cinema.raised,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => unawaited(context.push<void>(searchLocation)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(Icons.search, color: cinema.textMuted),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        strings.discoverSearchLabel,
                        style: CinemaText.reason(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OtherServers extends StatelessWidget {
  const _OtherServers({required this.others});

  final List<(ActiveInstance, DiscoveryProvider)> others;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: PosterRail.margin),
            child: Semantics(
              header: true,
              child: Text(
                strings.discoverOtherServers,
                style: CinemaText.railHeading(context),
              ),
            ),
          ),
          for (final (active, provider) in others)
            ListTile(
              minTileHeight: 48,
              title: Text(strings.discoverBrowseServer(active.instance.name)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () =>
                  unawaited(context.push<void>(provider.entryRoute().location)),
            ),
        ],
      ),
    );
  }
}
