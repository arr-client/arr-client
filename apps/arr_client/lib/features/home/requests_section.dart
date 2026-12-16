import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../artwork/row_thumbnail.dart';
import 'home_freshness.dart';
import 'home_section.dart';
import 'request_standing.dart';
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
            instanceId: answer.instanceId,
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
    required this.instanceId,
    required this.request,
    required this.title,
    required this.service,
    required this.onTap,
    super.key,
  });

  final HomeRequests which;
  final String instanceId;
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
    final standing = requestStanding(strings, request);
    final name =
        serverText(title?.title) ??
        (isMovie
            ? strings.homeRequestUnnamedMovie('${titleRef.tmdbId}')
            : strings.homeRequestUnnamedSeries('${titleRef.tmdbId}'));

    return ListTile(
      leading: ExcludeSemantics(
        child: PosterThumbnail(
          instanceId: instanceId,
          kind: isMovie ? MediaKind.movie : MediaKind.series,
          images: [?title?.poster],
          title: serverText(title?.title),
        ),
      ),
      title: Text(name),
      subtitle: details.isEmpty && standing == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (details.isNotEmpty) Text(details),
                if (standing != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: StateChip(
                      tone: standing.state.tone(context),
                      icon: standing.icon,
                      text: standing.word,
                    ),
                  ),
              ],
            ),
      onTap: onTap,
    );
  }
}
