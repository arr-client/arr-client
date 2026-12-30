import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/seerr_localizations.dart';
import '../routes.dart';
import 'extras_controllers.dart';
import 'labels.dart';
import 'manage/manage_rules.dart';
import 'request_look.dart';
import 'request_rules.dart';
import 'save_for_later.dart';
import 'seasons_controller.dart';
import 'seerr_source.dart';
import 'title_controller.dart';
import 'title_extras.dart';
import 'title_facts.dart';
import 'title_parts.dart';
import 'title_rails.dart';
import 'title_standing.dart';
import 'title_watch.dart';

class TitleScreen extends ConsumerWidget {
  const TitleScreen({required this.source, required this.wanted, super.key});

  final SeerrSource source;

  final DiscoveryRef wanted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (source, wanted);
    final state = ref.watch(titleProvider(key));
    Future<void> refresh() async {
      ref.invalidate(seasonsProvider);
      ref.read(railsRefreshProvider(key).notifier).again();
      await ref.read(titleProvider(key).notifier).refresh();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(switch (state) {
          ViewData(:final value) => value.title.title,
          ViewLoading() || ViewError() => '',
        }),
        actions: [
          if (state case ViewData(:final value))
            ShareTitleButton(ShareTitle.ofDiscovery(value.title)),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: SeerrLocalizations.of(context).refresh,
            onPressed: () => unawaited(refresh()),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: refresh,
          child: StateScaffold<TitlePage>(
            state: state,
            itemId: wanted,
            skeleton: (_) => const TitleSkeleton(),
            onRetry: () => unawaited(refresh()),
            builder: (context, page, {required isStale}) => _Title(
              source: source,
              page: page,
              isStale: isStale,
              onRetry: () => unawaited(refresh()),
            ),
          ),
        ),
      ),
    );
  }
}

enum _Offer { none, checking, noSeasons, open }

class _Title extends ConsumerWidget {
  const _Title({
    required this.source,
    required this.page,
    required this.isStale,
    required this.onRetry,
  });

  final SeerrSource source;
  final TitlePage page;
  final bool isStale;
  final VoidCallback onRetry;

  _Offer _offer(WidgetRef ref, {required bool is4k}) {
    final title = page.title;
    final user = page.user;
    if (user == null || requestBlock(title, user, is4k: is4k) != null) {
      return _Offer.none;
    }
    if (title.mediaType == DiscoveryMediaType.movie) return _Offer.open;
    final seasons = ref.watch(
      seasonsProvider((source: source, tmdbId: title.tmdbId, is4k: is4k)),
    );
    if (seasons.isLoading) return _Offer.checking;
    return switch (seasons.value) {
      Ok(:final value) when !value.seasons.any((season) => season.isOpen) =>
        _Offer.noSeasons,
      _ => _Offer.open,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SeerrLocalizations.of(context);
    final title = page.title;
    final user = page.user;
    final offer = _offer(ref, is4k: false);
    final offer4k = shows4k(title, user) ? _offer(ref, is4k: true) : null;
    final picture = page.facts.backdrop;
    final backdrop = picture == null
        ? null
        : artworkImageOf(context, source.artwork, picture);
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(screenMargin(constraints.maxWidth)),
        children: [
          TitleHeader(
            title: title.title,
            backdrop: backdrop,
            poster: TitlePoster(
              title: title,
              artwork: source.artwork,
              width: TitleHeader.posterWidth,
            ),
            heroTag: ('title-poster', title.mediaType, title.tmdbId),
            factLine: titleFacts(strings, title),
            rating: switch (title.rating) {
              final rating? => strings.titleRating(rating),
              null => null,
            },
            action: _primary(context, offer),
          ),
          TitleFactsBlock(
            facts: page.facts,
            type: title.mediaType,
            today: ref.watch(titleClockProvider)(),
            onOpen: (facet) => unawaited(
              context.push<void>(
                facetRoute(source.instanceId, title.mediaType, facet).location,
              ),
            ),
          ),
          if (page.userFailure case final failure?) ...[
            const SizedBox(height: 16),
            Text(strings.permissionsUnread),
            Text(failureMessage(context, failure)),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: onRetry,
                child: Text(UiLocalizations.of(context).retry),
              ),
            ),
          ],
          SaveForLater(source: source, title: title),
          ..._variant(context, offer, is4k: false),
          if (offer4k != null) ..._variant(context, offer4k, is4k: true),
          SeasonsSection(
            source: source,
            title: title,
            standing: page.standing,
            with4k: offer4k != null,
          ),
          RequestsSection(
            source: source,
            title: title,
            standing: page.standing,
            with4k: offer4k != null,
          ),
          TitleExtrasSection(source: source, extras: page.extras),
          ...titleRails(
            context,
            source: source,
            cast: page.extras.cast,
            wanted: DiscoveryRef(
              mediaType: title.mediaType,
              tmdbId: title.tmdbId,
            ),
          ),
          WhereToWatch(source: source, regions: page.facts.watch),
          if (user != null && mayReport(user) && title.mediaId != null) ...[
            const SizedBox(height: 24),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: isStale
                    ? null
                    : () => unawaited(
                        context.push<void>(
                          ModuleRoute(
                            instanceId: source.instanceId,
                            path: titlePath(reportIssuePattern, title),
                          ).location,
                        ),
                      ),
                icon: const Icon(Icons.report_problem_outlined),
                label: Text(strings.reportIssue),
              ),
            ),
          ],
        ],
      ),
    );
  }

  TitleAction? _primary(BuildContext context, _Offer offer) {
    final strings = SeerrLocalizations.of(context);
    final title = page.title;
    if (offer == _Offer.open || offer == _Offer.checking) {
      return TitleAction.button(
        label: strings.request,
        icon: Icons.add,
        onPressed: isStale || offer == _Offer.checking
            ? null
            : () => unawaited(
                context.push<void>(
                  source.requests.requestRoute(title, is4k: false).location,
                ),
              ),
      );
    }
    return null;
  }

  List<Widget> _variant(
    BuildContext context,
    _Offer offer, {
    required bool is4k,
  }) {
    final strings = SeerrLocalizations.of(context);
    final title = page.title;
    final availability = is4k ? title.availability4k : title.availability;
    final status = is4k ? title.requestStatus4k : title.requestStatus;
    final VoidCallback? request = isStale || offer == _Offer.checking
        ? null
        : () => unawaited(
            context.push<void>(
              source.requests.requestRoute(title, is4k: is4k).location,
            ),
          );
    final label = Text(is4k ? strings.request4k : strings.request);

    return [
      const SizedBox(height: 24),
      Semantics(
        header: true,
        child: Text(
          is4k ? strings.variant4k : strings.variantStandard,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      if (requestLook(strings, status, availability, forTitle: true)
          case final look?)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: RequestStateChip(look),
          ),
        )
      else
        IconLine(
          availabilityIcon(availability),
          availabilityLabel(strings, availability),
        ),
      if (newestRequestNote(strings, status, availability) case final note?)
        Padding(padding: const EdgeInsets.only(top: 4), child: Text(note)),
      if (offer == _Offer.noSeasons) ...[
        const SizedBox(height: 8),
        Text(strings.noSeasonsOpen),
      ] else if (offer != _Offer.none && is4k) ...[
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton(onPressed: request, child: label),
        ),
      ],
    ];
  }
}
