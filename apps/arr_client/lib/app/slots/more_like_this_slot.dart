library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../features/calendar/today.dart';
import '../../features/discover/discover_quick_press.dart';
import '../../features/discover/discover_rail_view.dart';
import '../../features/discover/discover_rails_data.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../providers.dart';
import 'detail_refresh.dart';
import 'more_like_this_data.dart';

class MoreLikeThisSlot extends ConsumerWidget {
  const MoreLikeThisSlot({required this.item, required this.tmdbId, super.key});

  final ItemRef item;

  final int? tmdbId;

  DiscoveryRef? get _ref {
    final id = tmdbId;
    if (id == null || id <= 0) return null;
    return switch (item.kind) {
      MediaKind.movie => DiscoveryRef(
        mediaType: DiscoveryMediaType.movie,
        tmdbId: id,
      ),
      MediaKind.series => DiscoveryRef(
        mediaType: DiscoveryMediaType.series,
        tmdbId: id,
      ),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = _ref;
    final scope = ref.watch(scopeProvider);
    final source = scope?.providers(CapabilityKind.discovery).firstOrNull;
    if (title == null || scope == null || source == null) {
      return const SizedBox.shrink();
    }
    final key = (item: item, title: title);
    final read = ref.watch(moreLikeThisProvider(key));
    final notifier = ref.read(moreLikeThisProvider(key).notifier);
    ref.listen(
      detailRefreshProvider(item),
      (_, _) => unawaited(notifier.reload()),
    );
    final strings = AppLocalizations.of(context);
    final titles = read.titles;
    if (titles == null) {
      if (read.failure != null && !read.reading) {
        return _Retry(onRetry: () => unawaited(notifier.reload()));
      }
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: DiscoverRailSkeleton(
          title: strings.moreLikeThisTitle,
          note: strings.moreLikeThisNote,
        ),
      );
    }
    if (titles.isEmpty) return const SizedBox.shrink();
    final provider = scope
        .instance(read.discoveryId ?? '')
        ?.capability(CapabilityKind.discovery);
    if (provider == null) return const SizedBox.shrink();
    final artwork = scope.instance(read.discoveryId!)?.context.artwork;
    final now = ref.read(clockProvider)();
    final old = read.staleSince(now);
    final stamp = read.reading ? null : old;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PosterRail(
            title: strings.moreLikeThisTitle,
            note: strings.moreLikeThisNote,
            itemCount: titles.length,
            readAt: stamp,
            withReason: true,
            itemBuilder: (context, index, width) {
              final entry = titles[index];
              final held = read.held[entry.tmdbId];
              final heldChip = held == null
                  ? null
                  : PosterChip(
                      icon: held.state.stateIcon,
                      label: held.state.stateLabel(UiLocalizations.of(context)),
                      color: held.state.tone(context).accent,
                    );
              final reason = entry.year?.toString();
              final press = discoverQuickPress(
                context,
                ref,
                instanceId: read.discoveryId!,
                title: entry,
                artwork: artwork,
                reason: reason,
                isStale: old != null,
                held: heldChip,
                onOpen: () => _open(context, ref, provider, entry, held),
                onRequested: () => unawaited(notifier.reload()),
              );
              return PosterCard(
                key: ValueKey((entry.mediaType, entry.tmdbId)),
                kind: entry.mediaType == DiscoveryMediaType.movie
                    ? MediaKind.movie
                    : MediaKind.series,
                images: [?entry.poster],
                artwork: artwork,
                title: entry.title,
                width: width,
                reason: reason,
                chip: heldChip ?? _requestedChip(strings, entry),
                rating: entry.rating,
                index: index,
                count: titles.length,
                heroTag: held == null
                    ? ('title-poster', entry.mediaType, entry.tmdbId)
                    : null,
                onTap: () =>
                    unawaited(_open(context, ref, provider, entry, held)),
                onLongPress: press.onLongPress,
                longPressLabel: press.longPressLabel,
              );
            },
          ),
          if (read.failure != null && !read.reading)
            _Retry(onRetry: () => unawaited(notifier.reload())),
        ],
      ),
    );
  }

  PosterChip? _requestedChip(AppLocalizations strings, DiscoveryTitle entry) =>
      standingOf(entry) == TitleStanding.requested
      ? PosterChip(icon: Icons.hourglass_top, label: strings.discoverRequested)
      : null;

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    DiscoveryProvider provider,
    DiscoveryTitle entry,
    LibraryItem? held,
  ) async {
    final library = held == null
        ? null
        : ref
              .read(scopeProvider)
              ?.instance(item.instanceId)
              ?.capability(CapabilityKind.library);
    final route = library != null && held != null
        ? library.detailRoute(held.ref)
        : provider.detailRoute(entry);
    await context.push<void>(route.location);
  }
}

class _Retry extends StatelessWidget {
  const _Retry({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: pageMargin(context)),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: onRetry,
          child: Semantics(
            label: strings.moreLikeThisRetrySpoken,
            excludeSemantics: true,
            child: Text(strings.moreLikeThisRetry),
          ),
        ),
      ),
    );
  }
}
