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
import '../calendar/today.dart';
import '../discover/discover_rail_view.dart';
import '../discover/discover_rails_data.dart';

DiscoverRailKey? trendingKeyOf(ProfileScope? scope) {
  final source = scope?.providers(CapabilityKind.discovery).firstOrNull;
  if (source == null) return null;
  return (source.$1.instance.id, DiscoveryCategory.trending);
}

List<DiscoveryTitle> trendingNotHeld(List<DiscoveryTitle> titles) => [
  for (final title in titles)
    if (standingOf(title) == null) title,
];

Future<void> reloadTrending(WidgetRef ref) {
  final key = trendingKeyOf(ref.read(scopeProvider));
  if (key == null) return Future.value();
  final rail = discoverRailProvider(key);
  if (!ref.read(rail.exists)) return Future.value();
  return ref.read(rail.notifier).reload();
}

class HomeTrending extends ConsumerWidget {
  const HomeTrending({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(scopeProvider);
    final source = scope?.providers(CapabilityKind.discovery).firstOrNull;
    if (scope == null || source == null) return const SizedBox.shrink();
    final (active, provider) = source;
    final instanceId = active.instance.id;
    final strings = AppLocalizations.of(context);
    final rail = ref.watch(
      discoverRailProvider((instanceId, DiscoveryCategory.trending)),
    );
    final title = strings.homeRailTrending;
    final note = strings.homeRailTrendingNote(active.instance.name);
    final read = rail.titles;
    if (read == null) {
      if (rail.failure != null && !rail.reading) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: DiscoverRailSkeleton(title: title, note: note),
      );
    }
    final titles = trendingNotHeld(read);
    if (titles.isEmpty) return const SizedBox.shrink();
    final now = ref.read(clockProvider)();
    final artwork = active.context.artwork;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: PosterRail(
        title: title,
        note: note,
        itemCount: titles.length,
        readAt: rail.staleSince(now),
        withReason: true,
        onSeeAll: () =>
            context.go(destinationLocation(AppDestination.discover)),
        itemBuilder: (context, index, width) {
          final entry = titles[index];
          return PosterCard(
            key: ValueKey(('trending', entry.mediaType, entry.tmdbId)),
            kind: entry.mediaType == DiscoveryMediaType.movie
                ? MediaKind.movie
                : MediaKind.series,
            images: [?entry.poster],
            artwork: artwork,
            title: entry.title,
            width: width,
            reason: discoverReason(context, entry, upcoming: false, now: now),
            rating: entry.rating,
            index: index,
            count: titles.length,
            onTap: () => unawaited(_open(context, ref, provider, entry)),
          );
        },
      ),
    );
  }

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    DiscoveryProvider provider,
    DiscoveryTitle title,
  ) async {
    await context.push<void>(provider.detailRoute(title).location);
    if (context.mounted) ref.read(discoverReloadProvider.notifier).again();
  }
}
