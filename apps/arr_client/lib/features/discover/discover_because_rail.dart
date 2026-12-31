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
import 'discover_because_data.dart';
import 'discover_quick_press.dart';
import 'discover_rail_view.dart';
import 'discover_rails_data.dart';
import 'hidden_titles_data.dart';

class DiscoverBecauseRail extends ConsumerWidget {
  const DiscoverBecauseRail({
    required this.discoveryId,
    required this.libraryId,
    required this.mediaType,
    required this.provider,
    super.key,
  });

  final String discoveryId;

  final String libraryId;

  final DiscoveryMediaType mediaType;

  final DiscoveryProvider provider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final movies = mediaType == DiscoveryMediaType.movie;
    final key = (
      discoveryId: discoveryId,
      libraryId: libraryId,
      mediaType: mediaType,
    );
    final rail = ref.watch(discoverBecauseShownProvider(key));
    final title = movies
        ? strings.discoverRailBecauseMovies
        : strings.discoverRailBecauseSeries;
    final note = movies
        ? strings.discoverBecauseYouHaveNoteMovies
        : strings.discoverBecauseYouHaveNote;
    final entries = rail.entries;
    final Widget content;
    if (entries == null) {
      content = rail.failure != null && !rail.reading
          ? DiscoverRailFailed(
              title: title,
              note: note,
              failure: rail.failure!,
              onRetry: () => unawaited(
                ref.read(discoverBecauseProvider(key).notifier).reload(),
              ),
            )
          : DiscoverRailSkeleton(title: title, note: note);
    } else if (entries.isEmpty) {
      return const SizedBox.shrink();
    } else {
      final now = ref.read(clockProvider)();
      final artwork = ref
          .watch(scopeProvider)
          ?.instance(discoveryId)
          ?.context
          .artwork;
      final stale = rail.staleSince(now);
      content = PosterRail(
        title: title,
        note: note,
        itemCount: entries.length,
        readAt: stale,
        withReason: true,
        itemBuilder: (context, index, width) {
          final entry = entries[index];
          final reason = entry.becauseOf.isEmpty
              ? null
              : strings.discoverBecause(entry.becauseOf.join(', '));
          final press = discoverQuickPress(
            context,
            ref,
            instanceId: discoveryId,
            title: _titleOf(entry),
            artwork: artwork,
            reason: reason,
            isStale: stale != null,
            stateKnown: false,
            onOpen: () => _open(context, ref, entry),
            onRequested: () =>
                ref.read(discoverReloadProvider.notifier).again(),
          );
          return PosterCard(
            key: ValueKey((entry.mediaType, entry.tmdbId)),
            kind: movies ? MediaKind.movie : MediaKind.series,
            images: [?entry.poster],
            artwork: artwork,
            title: entry.title,
            width: width,
            reason: reason,
            chip: entry.requested
                ? PosterChip(
                    icon: Icons.hourglass_top,
                    label: strings.discoverRequested,
                  )
                : null,
            rating: entry.rating,
            index: index,
            count: entries.length,
            onTap: () => unawaited(_open(context, ref, entry)),
            onLongPress: press.onLongPress,
            longPressLabel: press.longPressLabel,
          );
        },
      );
    }
    return Padding(padding: const EdgeInsets.only(top: 16), child: content);
  }

  DiscoveryTitle _titleOf(DiscoveryEntry entry) => DiscoveryTitle(
    tmdbId: entry.tmdbId,
    mediaType: entry.mediaType,
    title: entry.title,
    tvdbId: entry.tvdbId,
    year: entry.year,
    rating: entry.rating,
    poster: entry.poster,
    availability: entry.requested ? Availability.pending : Availability.unknown,
    availability4k: Availability.unknown,
    requestStatus: entry.requested ? RequestStatus.pending : null,
  );

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    DiscoveryEntry entry,
  ) async {
    final route = provider.detailRoute(_titleOf(entry));
    await context.push<void>(route.location);
    if (context.mounted) ref.read(discoverReloadProvider.notifier).again();
  }
}
