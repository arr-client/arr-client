library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../calendar/today.dart';
import '../../discover/discover_rail_view.dart';
import '../../discover/discover_requests_data.dart';
import '../../discover/discover_requests_rail.dart';
import '../home_section.dart';

const requestRailHeadingLines = 24;

enum RequestShelf { ready, coming, waiting }

RequestShelf? requestShelfOf(MediaRequest request) =>
    switch (requestStandingOf(request)) {
      RequestStanding.ready || RequestStanding.partly => RequestShelf.ready,
      RequestStanding.beingAdded => RequestShelf.coming,
      RequestStanding.waiting => RequestShelf.waiting,
      _ => null,
    };

Map<RequestShelf, List<MediaRequest>> requestShelves(
  List<MediaRequest> requests,
) => {
  for (final shelf in RequestShelf.values)
    shelf: [
      for (final request in requests)
        if (requestShelfOf(request) == shelf) request,
    ],
};

RequestStateFilter requestFilterOf(RequestShelf shelf) => switch (shelf) {
  RequestShelf.ready => RequestStateFilter.available,
  RequestShelf.coming => RequestStateFilter.processing,
  RequestShelf.waiting => RequestStateFilter.pending,
};

class RequestRails extends ConsumerWidget {
  const RequestRails({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final instance = ref.watch(scopeProvider)?.instance(instanceId);
    final requests = instance?.capability(CapabilityKind.request);
    final discovery = instance?.capability(CapabilityKind.discovery);
    if (requests == null || discovery == null) {
      return const SizedBox.shrink();
    }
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
    final shelves = requestShelves(list);
    if (shelves.values.every((group) => group.isEmpty)) {
      return HomeNote(strings.requestRailsEmpty);
    }
    final now = ref.read(clockProvider)();
    final readAt = data.staleSince(now);
    final artwork = instance?.context.artwork;
    String heading(RequestShelf shelf) => switch (shelf) {
      RequestShelf.ready => strings.discoverRequestsReadyTitle,
      RequestShelf.coming => strings.requestRailsComing,
      RequestShelf.waiting => strings.discoverRequestWaiting,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final shelf in RequestShelf.values)
          if (shelves[shelf]! case final group when group.isNotEmpty)
            Padding(
              key: ValueKey(('request-rail', shelf)),
              padding: const EdgeInsets.only(top: 16),
              child: PosterRail(
                title: heading(shelf),
                titleLines: requestRailHeadingLines,
                itemCount: group.length,
                readAt: readAt,
                withReason: true,
                onSeeAll: () => unawaited(
                  context.push<void>(
                    requests
                        .requestsRoute(
                          state: requestFilterOf(shelf),
                          scope: RequestScope.own,
                        )
                        .location,
                  ),
                ),
                itemBuilder: (context, index, width) => RequestPoster(
                  key: ValueKey(('request', group[index].id)),
                  instanceId: instanceId,
                  provider: discovery,
                  request: group[index],
                  found: data.titles[group[index].titleRef],
                  artwork: artwork,
                  width: width,
                  index: index,
                  count: group.length,
                  now: now,
                ),
              ),
            ),
      ],
    );
  }
}
