library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/today.dart';
import 'discover_quick_sheet.dart';
import 'discover_rail_view.dart';
import 'discover_rails_data.dart';
import 'saved_titles_data.dart';

DiscoveryTitle skeletonOf(SavedTitle saved) => DiscoveryTitle(
  tmdbId: saved.tmdbId,
  mediaType: saved.mediaType,
  title: saved.title,
  year: saved.year,
  poster: saved.image,
  availability: Availability.unknown,
  availability4k: Availability.unknown,
);

class SavedTitlesRail extends ConsumerWidget {
  const SavedTitlesRail({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(scopeProvider);
    final state = ref.watch(savedTitlesProvider);
    final strings = AppLocalizations.of(context);
    final sources = {
      for (final (active, provider)
          in scope?.providers(CapabilityKind.discovery) ??
              const <(ActiveInstance, DiscoveryProvider)>[])
        active.instance.id: (active, provider),
    };
    final titles = savedVisible(state.titles, sources.keys.toSet());
    final notice = state.notice?.inRail == true ? state.notice : null;
    final line = switch (notice) {
      SavedNotice(kind: SavedNoticeKind.saved, :final title) =>
        strings.savedDoneSaved(title),
      SavedNotice(kind: SavedNoticeKind.removed, :final title) =>
        strings.savedDoneRemoved(title),
      SavedNotice(kind: SavedNoticeKind.failed) => strings.savedNotWritten,
      null => null,
    };
    final noticeLine = line == null
        ? null
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: PosterRail.margin),
            child: Semantics(
              liveRegion: true,
              child: Text(line, style: CinemaText.reason(context)),
            ),
          );
    if (titles.isEmpty) {
      return noticeLine == null
          ? const SizedBox.shrink()
          : Padding(padding: const EdgeInsets.only(top: 16), child: noticeLine);
    }
    final now = ref.read(clockProvider)();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PosterRail(
            title: strings.savedRailTitle,
            note: strings.savedRailNote,
            itemCount: titles.length,
            withReason: true,
            itemBuilder: (context, index, width) {
              final saved = titles[index];
              final (active, provider) = sources[saved.serviceId]!;
              return _SavedTile(
                key: ValueKey(('saved', saved.mediaType, saved.tmdbId)),
                saved: saved,
                index: index,
                count: titles.length,
                width: width,
                provider: provider,
                artwork: active.context.artwork,
                now: now,
              );
            },
          ),
          ?noticeLine,
        ],
      ),
    );
  }
}

class _SavedTile extends ConsumerWidget {
  const _SavedTile({
    required this.saved,
    required this.index,
    required this.count,
    required this.width,
    required this.provider,
    required this.artwork,
    required this.now,
    super.key,
  });

  final SavedTitle saved;

  final int index;

  final int count;

  final double width;

  final DiscoveryProvider provider;

  final ArtworkLoader? artwork;

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final standing = ref.watch(
      savedStandingProvider((saved.serviceId, saved.mediaType, saved.tmdbId)),
    );
    final read = standing.title;
    final entry = read ?? skeletonOf(saved);
    final movie = saved.mediaType == DiscoveryMediaType.movie;
    final kind = movie ? strings.discoverKindMovie : strings.discoverKindSeries;
    final year = saved.year;
    final reason = year == null
        ? kind
        : strings.discoverReason(kind, year.toString());
    final requests = ref
        .read(scopeProvider)
        ?.instance(saved.serviceId)
        ?.capability(CapabilityKind.request);
    return PosterCard(
      kind: movie ? MediaKind.movie : MediaKind.series,
      images: [?saved.image],
      artwork: artwork,
      title: saved.title,
      width: width,
      reason: reason,
      chip: read == null ? null : discoverChip(context, read),
      index: index,
      count: count,
      onTap: () => unawaited(_open(context, ref)),
      onLongPress: () => unawaited(_quick(context, ref, entry, reason)),
      longPressLabel: standingOf(entry) == null && requests != null
          ? strings.discoverQuickActionRequest
          : strings.discoverQuickActionLook,
      extraActions: {
        strings.savedActionRemove: () => unawaited(
          ref
              .read(savedTitlesProvider.notifier)
              .remove(saved.mediaType, saved.tmdbId, saved.title, inRail: true),
        ),
      },
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    await context.push<void>(provider.detailRoute(skeletonOf(saved)).location);
    if (context.mounted) ref.read(discoverReloadProvider.notifier).again();
  }

  Future<void> _quick(
    BuildContext context,
    WidgetRef ref,
    DiscoveryTitle entry,
    String reason,
  ) async {
    final requests = ref
        .read(scopeProvider)
        ?.instance(saved.serviceId)
        ?.capability(CapabilityKind.request);
    final choice = await showDiscoverQuickSheet(
      context,
      title: entry,
      instanceId: saved.serviceId,
      artwork: artwork,
      reason: reason,
      canRequest: requests != null,
    );
    if (!context.mounted) return;
    switch (choice) {
      case QuickChoice.open:
        await _open(context, ref);
      case QuickChoice.request when requests != null:
        await context.push<void>(
          requests.requestRoute(entry, is4k: false).location,
        );
        if (context.mounted) ref.read(discoverReloadProvider.notifier).again();
      case _:
    }
  }
}
