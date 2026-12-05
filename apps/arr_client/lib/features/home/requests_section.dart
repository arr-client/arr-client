import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'home_freshness.dart';
import 'home_section.dart';
import 'requests_data.dart';

class RequestsSection extends ConsumerWidget {
  const RequestsSection({required this.which, super.key});

  final HomeRequests which;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final provider = homeRequestsProvider(which);
    final answers = ref.watch(provider);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final scope = ref.watch(scopeProvider);
    final (capped, _) = capEachService<MediaRequest>(
      answers,
      (answer) => answer.value!,
    );

    void open(String instanceId, String location) {
      HomeFreshness.readRequestsOnReturn(context, which, instanceId);
      unawaited(context.push<void>(location));
    }

    ModuleRoute? listRoute(String instanceId) => scope
        ?.instance(instanceId)
        ?.capability(CapabilityKind.request)
        ?.requestsRoute();

    final rows = <Widget>[];
    for (final answer in capped) {
      for (final request in answer.value ?? const <MediaRequest>[]) {
        final title = ref
            .watch(
              homeRequestTitleProvider((
                which: which,
                instanceId: answer.instanceId,
                title: request.titleRef,
              )),
            )
            .value;
        final discovery = scope
            ?.instance(answer.instanceId)
            ?.capability(CapabilityKind.discovery);
        final route =
            which == HomeRequests.own && title != null && discovery != null
            ? discovery.detailRoute(title)
            : listRoute(answer.instanceId);
        rows.add(
          _RequestTile(
            key: ValueKey((answer.instanceId, request.id)),
            which: which,
            request: request,
            title: title,
            service: answers.length > 1 ? answer.name : null,
            onTap: route == null
                ? null
                : () => open(answer.instanceId, route.location),
          ),
        );
      }
    }

    return HomeSection(
      title: switch (which) {
        HomeRequests.pending => strings.homePendingRequests,
        HomeRequests.own => strings.homeOwnRequests,
      },
      children: [
        ...homeServiceStates(
          context,
          answers,
          onRetry: (id) =>
              unawaited(ref.read(provider.notifier).reload(instanceId: id)),
        ),
        ...rows,
        if (rows.isEmpty && answers.anyRead)
          HomeNote(switch (which) {
            _ when !answers.allRead => strings.homeNoRequestsKnown,
            HomeRequests.pending => strings.homeNothingPending,
            HomeRequests.own => strings.homeNoOwnRequests,
          }),
        for (final answer in answers)
          if (listRoute(answer.instanceId) case final route?)
            HomeSectionLink(
              label: answers.length > 1
                  ? strings.homeAllRequestsIn(answer.name)
                  : strings.homeAllRequests,
              onPressed: () => open(answer.instanceId, route.location),
            ),
      ],
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({
    required this.which,
    required this.request,
    required this.title,
    required this.service,
    required this.onTap,
    super.key,
  });

  final HomeRequests which;
  final MediaRequest request;

  final DiscoveryTitle? title;

  final String? service;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final titleRef = request.titleRef;
    final isMovie = titleRef.mediaType == DiscoveryMediaType.movie;
    final seasons = [...request.seasons]..sort();
    final requester = serverText(request.requestedBy.name);
    final details = [
      if (title?.year case final year?) '$year',
      if (request.is4k) strings.homeRequest4k,
      if (seasons.isNotEmpty)
        strings.homeRequestSeasons(
          seasons.length,
          [
            for (final season in seasons)
              season == 0 ? strings.homeRequestSpecials : '$season',
          ].join(', '),
        ),
      if (which == HomeRequests.pending && requester != null)
        strings.homeRequestedBy(requester),
      ?service,
    ].join(' · ');
    final standing = which == HomeRequests.own
        ? _standing(strings, request)
        : null;

    return ListTile(
      leading: Icon(isMovie ? Icons.movie_outlined : Icons.tv_outlined),
      title: Text(
        serverText(title?.title) ??
            (isMovie
                ? strings.homeRequestUnnamedMovie('${titleRef.tmdbId}')
                : strings.homeRequestUnnamedSeries('${titleRef.tmdbId}')),
      ),
      subtitle: details.isEmpty && standing == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (details.isNotEmpty) Text(details),
                if (standing != null) Text(standing),
              ],
            ),
      onTap: onTap,
    );
  }
}

String? _standing(AppLocalizations strings, MediaRequest request) {
  final status = switch (request.status) {
    RequestStatus.pending => strings.homeRequestPending,
    RequestStatus.approved => strings.homeRequestApproved,
    RequestStatus.declined => strings.homeRequestDeclined,
    RequestStatus.failed => strings.homeRequestFailed,
    RequestStatus.completed => strings.homeRequestCompleted,
    RequestStatus.unknown => null,
  };
  final availability = switch ((request.status, request.availability)) {
    (RequestStatus.pending || RequestStatus.declined, _) => null,
    (_, Availability.processing) => strings.homeRequestProcessing,
    (_, Availability.partial) => strings.homeRequestPartial,
    (_, Availability.available) => strings.homeRequestAvailable,
    (_, Availability.deleted) => strings.homeRequestRemoved,
    _ => null,
  };
  final both = [?status, ?availability].join(' · ');
  return both.isEmpty ? null : both;
}
