import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'home_section.dart';
import 'requests_data.dart';

/// The requests waiting for the user's approval, or the user's own newest ones
/// (spec story 9). Each service's are listed together, newest first, as
/// requests carry no time to merge them by. Changing them is left to the
/// service's own screens, which the rows and the buttons below lead to.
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
    // How many are left out is not said: only one page is read.
    final (capped, _) = capEachService<MediaRequest>(
      answers,
      (answer) => answer.value!,
    );

    // Reads again on the way back: a request may have been changed there.
    Future<void> open(String instanceId, String location) async {
      await context.push<void>(location);
      if (context.mounted) {
        await ref.read(provider.notifier).reload(instanceId: instanceId);
      }
    }

    ModuleRoute? listRoute(String instanceId) => scope
        ?.instance(instanceId)
        ?.capability(CapabilityKind.request)
        ?.requestsRoute();

    final rows = <Widget>[];
    for (final answer in capped) {
      for (final request in answer.value ?? const <MediaRequest>[]) {
        // Watched here, so that a row scrolled away does not forget it.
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
        // A pending request is decided on the list. The user's own leads to
        // its title, where that was read.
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
                : () => unawaited(open(answer.instanceId, route.location)),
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
              onPressed: () =>
                  unawaited(open(answer.instanceId, route.location)),
            ),
      ],
    );
  }
}

/// One request: what it asks for and, for the user's own, how it stands.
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

  /// Null while it is read, and where it cannot be.
  final DiscoveryTitle? title;

  /// Whose it is, where there is more than one.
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
      // A year is a name, not a quantity: no digit grouping.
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

/// Where the request is and, once approved, how far what it asked for has got.
/// Null where neither says anything the app knows.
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
