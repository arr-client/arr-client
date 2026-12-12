library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/standing.dart';
import '../l10n/generated/seerr_localizations.dart';
import '../routes.dart';
import 'request_look.dart';
import 'seerr_source.dart';
import 'standing_look.dart';

class SeasonsSection extends StatelessWidget {
  const SeasonsSection({
    required this.source,
    required this.title,
    required this.standing,
    required this.with4k,
    super.key,
  });

  final SeerrSource source;

  final DiscoveryTitle title;

  final TitleStanding standing;

  final bool with4k;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    if (standing.seasons.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        Semantics(
          header: true,
          child: Text(
            strings.seasons,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: 4),
        Text(strings.seasonTracking),
        const SizedBox(height: 8),
        for (final season in standing.seasons)
          _SeasonRow(
            source: source,
            title: title,
            season: season,
            with4k: with4k,
          ),
      ],
    );
  }
}

class _SeasonRow extends StatelessWidget {
  const _SeasonRow({
    required this.source,
    required this.title,
    required this.season,
    required this.with4k,
  });

  final SeerrSource source;

  final DiscoveryTitle title;

  final SeasonStanding season;

  final bool with4k;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final count = season.episodeCount;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: theme.colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: MergeSemantics(
          child: InkWell(
            onTap: () => unawaited(
              context.push<void>(
                ModuleRoute(
                  instanceId: source.instanceId,
                  path: seasonPath(
                    DiscoveryRef(
                      mediaType: title.mediaType,
                      tmdbId: title.tmdbId,
                    ),
                    season.number,
                  ),
                ).location,
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
                child: Semantics(
                  hint: strings.seasonOpensEpisodes,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              seasonName(strings, season.number),
                              style: theme.textTheme.titleMedium,
                            ),
                            if (count != null)
                              Text(strings.episodeCount(count)),
                            _variant(strings, is4k: false),
                            if (with4k) _variant(strings, is4k: true),
                          ],
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: ExcludeSemantics(
                          child: Icon(Icons.chevron_right),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _variant(SeerrLocalizations strings, {required bool is4k}) {
    final variant = season.variant(is4k: is4k);
    final look = seasonLook(strings, variant.state);
    final names = variant.requesters
        .map(serverText)
        .whereType<String>()
        .join(', ');
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StandingChip(
            look,
            text: with4k
                ? (is4k
                      ? strings.in4k(look.word)
                      : strings.inStandard(look.word))
                : null,
          ),
          if (names.isNotEmpty) Text(strings.requestedBy(names)),
        ],
      ),
    );
  }
}

class RequestsSection extends StatelessWidget {
  const RequestsSection({
    required this.source,
    required this.title,
    required this.standing,
    required this.with4k,
    super.key,
  });

  final SeerrSource source;

  final DiscoveryTitle title;

  final TitleStanding standing;

  final bool with4k;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final requests = [
      for (final request in standing.requests)
        if (with4k || !request.is4k) request,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        Semantics(
          header: true,
          child: Text(
            strings.requestsTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        if (!standing.viewerKnown)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(strings.titleRequestsHidden),
          )
        else ...[
          if (!standing.seesEveryone)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(strings.titleRequestsOwnOnly),
            ),
          if (requests.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                standing.seesEveryone
                    ? strings.titleRequestsEveryone
                    : strings.titleRequestsOwn,
              ),
            ),
          for (final request in requests)
            _RequestRow(
              source: source,
              request: request,
              availability: request.is4k
                  ? title.availability4k
                  : title.availability,
              with4k: with4k,
            ),
        ],
      ],
    );
  }
}

class _RequestRow extends StatelessWidget {
  const _RequestRow({
    required this.source,
    required this.request,
    required this.availability,
    required this.with4k,
  });

  final SeerrSource source;

  final TitleRequest request;

  final Availability availability;

  final bool with4k;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final name = serverText(request.requestedBy.name);
    final created = request.createdAt;
    final look = requestLook(strings, request.status, availability);
    final facts = [
      if (created != null) strings.requestedOn(formatDay(context, created)),
      if (with4k) request.is4k ? strings.variant4k : strings.variantStandard,
      ?seasonsLabel(strings, request.seasons),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (name != null)
                  Text(
                    strings.requestedBy(name),
                    style: theme.textTheme.titleSmall,
                  ),
                if (facts.isNotEmpty) Text(facts),
                if (look != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: RequestStateChip(look),
                  ),
              ],
            ),
          ),
          if (request.mayOpen)
            TextButton.icon(
              onPressed: () => unawaited(
                context.push<void>(
                  ModuleRoute(
                    instanceId: source.instanceId,
                    path: requestsPattern,
                    query: {'request': '${request.id}'},
                  ).location,
                ),
              ),
              icon: const Icon(Icons.open_in_new),
              label: Text(strings.openInRequests),
            ),
        ],
      ),
    );
  }
}
