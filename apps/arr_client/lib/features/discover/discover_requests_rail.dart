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
import 'discover_requests_data.dart';

PosterChip? requestChip(AppLocalizations strings, MediaRequest request) {
  PosterChip chip(ItemState state, IconData icon, String label, bool tinted) =>
      PosterChip(
        icon: icon,
        label: label,
        color: tinted ? ItemStateColors.dark.of(state).accent : null,
      );
  return switch (requestStandingOf(request)) {
    RequestStanding.ready => chip(
      ItemState.downloaded,
      Icons.check_circle,
      strings.discoverRequestReady,
      true,
    ),
    RequestStanding.partly => chip(
      ItemState.partial,
      Icons.incomplete_circle,
      strings.discoverPartlyAvailable,
      true,
    ),
    RequestStanding.waiting => chip(
      ItemState.needsAttention,
      Icons.schedule,
      strings.discoverRequestWaiting,
      false,
    ),
    RequestStanding.beingAdded => chip(
      ItemState.downloading,
      Icons.downloading,
      strings.discoverRequestAdding,
      false,
    ),
    RequestStanding.declined => chip(
      ItemState.missing,
      Icons.block,
      strings.discoverRequestDeclined,
      true,
    ),
    RequestStanding.failed => chip(
      ItemState.missing,
      Icons.error_outline,
      strings.discoverRequestFailed,
      true,
    ),
    RequestStanding.removed => chip(
      ItemState.unmonitored,
      Icons.delete_outline,
      strings.discoverRequestRemoved,
      false,
    ),
    RequestStanding.blocklisted => chip(
      ItemState.unmonitored,
      Icons.block,
      strings.discoverRequestBlocklisted,
      false,
    ),
    null => null,
  };
}

class DiscoverRequestsRail extends ConsumerWidget {
  const DiscoverRequestsRail({
    required this.instanceId,
    required this.provider,
    required this.requests,
    super.key,
  });

  final String instanceId;

  final DiscoveryProvider provider;

  final RequestProvider requests;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final data = ref.watch(discoverRequestsProvider(instanceId));
    final list = data.requests;
    final title = strings.discoverRequestsTitle;
    if (list == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: data.failure != null && !data.reading
            ? DiscoverRailFailed(
                title: title,
                failure: data.failure!,
                onRetry: () => unawaited(
                  ref
                      .read(discoverRequestsProvider(instanceId).notifier)
                      .reload(),
                ),
              )
            : DiscoverRailSkeleton(title: title),
      );
    }
    final ready = [
      for (final request in list)
        if (isReadyRequest(request)) request,
    ];
    final rest = [
      for (final request in list)
        if (!isReadyRequest(request)) request,
    ];
    final now = ref.read(clockProvider)();
    final readAt = data.staleSince(now);
    final artwork = ref
        .watch(scopeProvider)
        ?.instance(instanceId)
        ?.context
        .artwork;
    Widget rail(String heading, String note, List<MediaRequest> group) =>
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: PosterRail(
            title: heading,
            note: note,
            itemCount: group.length,
            readAt: readAt,
            withReason: true,
            onSeeAll: () => unawaited(
              context.push<void>(requests.requestsRoute().location),
            ),
            itemBuilder: (context, index, width) => _RequestPoster(
              key: ValueKey(('request', group[index].id)),
              instanceId: instanceId,
              provider: provider,
              request: group[index],
              found: data.titles[group[index].titleRef],
              artwork: artwork,
              width: width,
              index: index,
              count: group.length,
              now: now,
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (ready.isNotEmpty)
          rail(
            strings.discoverRequestsReadyTitle,
            strings.discoverRequestsReadyNote,
            ready,
          ),
        if (rest.isNotEmpty) rail(title, strings.discoverRequestsNote, rest),
      ],
    );
  }
}

class _RequestPoster extends ConsumerWidget {
  const _RequestPoster({
    required this.instanceId,
    required this.provider,
    required this.request,
    required this.found,
    required this.artwork,
    required this.width,
    required this.index,
    required this.count,
    required this.now,
    super.key,
  });

  final String instanceId;

  final DiscoveryProvider provider;

  final MediaRequest request;

  final DiscoveryTitle? found;

  final ArtworkLoader? artwork;

  final double width;

  final int index;

  final int count;

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final movie = request.titleRef.mediaType == DiscoveryMediaType.movie;
    final kind = movie ? strings.discoverKindMovie : strings.discoverKindSeries;
    final known = found;
    final title = _titleOf(kind);
    final reason = known == null
        ? null
        : discoverReason(context, known, upcoming: false, now: now);
    final standing = requestStandingOf(request);
    final sheet =
        standing == RequestStanding.ready ||
        standing == RequestStanding.partly ||
        standing == RequestStanding.waiting ||
        standing == RequestStanding.beingAdded;
    return PosterCard(
      kind: movie ? MediaKind.movie : MediaKind.series,
      images: [?known?.poster],
      artwork: artwork,
      title: title.title,
      width: width,
      reason: reason,
      chip: requestChip(strings, request),
      index: index,
      count: count,
      onTap: () => unawaited(_open(context, ref, title)),
      onLongPress: () => unawaited(
        sheet
            ? _quick(context, ref, title, reason)
            : _open(context, ref, title),
      ),
      longPressLabel: sheet
          ? strings.discoverQuickActionLook
          : strings.discoverRequestOpenTitle,
    );
  }

  DiscoveryTitle _titleOf(String kind) {
    final known = found;
    return DiscoveryTitle(
      tmdbId: request.titleRef.tmdbId,
      mediaType: request.titleRef.mediaType,
      title: known?.title ?? kind,
      availability: request.availability,
      availability4k: Availability.unknown,
      requestStatus: request.status,
      mediaId: known?.mediaId,
      tvdbId: known?.tvdbId,
      year: known?.year,
      releaseDate: known?.releaseDate,
      rating: known?.rating,
      overview: known?.overview,
      genreIds: known?.genreIds ?? const [],
      poster: known?.poster,
    );
  }

  Future<void> _quick(
    BuildContext context,
    WidgetRef ref,
    DiscoveryTitle title,
    String? reason,
  ) async {
    final choice = await showDiscoverQuickSheet(
      context,
      title: title,
      instanceId: instanceId,
      artwork: artwork,
      reason: reason,
      canRequest: false,
    );
    if (!context.mounted) return;
    if (choice == QuickChoice.open) await _open(context, ref, title);
  }

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    DiscoveryTitle title,
  ) async {
    await context.push<void>(provider.detailRoute(title).location);
    if (context.mounted) ref.read(discoverReloadProvider.notifier).again();
  }
}
