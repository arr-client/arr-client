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
import 'discover_rails_data.dart';

String discoverRailTitle(
  AppLocalizations strings,
  DiscoveryCategory category,
) => switch (category) {
  DiscoveryCategory.trending => strings.discoverRailTrending,
  DiscoveryCategory.popularMovies => strings.discoverRailPopularMovies,
  DiscoveryCategory.popularSeries => strings.discoverRailPopularSeries,
  DiscoveryCategory.upcomingMovies => strings.discoverRailUpcomingMovies,
  DiscoveryCategory.upcomingSeries => strings.discoverRailUpcomingSeries,
};

bool _upcoming(DiscoveryCategory category) =>
    category == DiscoveryCategory.upcomingMovies ||
    category == DiscoveryCategory.upcomingSeries;

String? discoverReason(
  BuildContext context,
  DiscoveryTitle title, {
  required bool upcoming,
  required DateTime now,
}) {
  final strings = AppLocalizations.of(context);
  final kind = title.mediaType == DiscoveryMediaType.movie
      ? strings.discoverKindMovie
      : strings.discoverKindSeries;
  final date = title.releaseDate;
  final detail = upcoming && date != null
      ? formatCompactWhen(context, date, now: now, withTime: false)
      : title.year?.toString();
  return detail == null ? kind : strings.discoverReason(kind, detail);
}

PosterChip? discoverChip(BuildContext context, DiscoveryTitle title) {
  final strings = AppLocalizations.of(context);
  return switch (standingOf(title)) {
    TitleStanding.available => PosterChip(
      icon: Icons.check_circle,
      label: strings.discoverAvailable,
      color: ItemStateColors.dark.of(ItemState.downloaded).accent,
    ),
    TitleStanding.partly => PosterChip(
      icon: Icons.incomplete_circle,
      label: strings.discoverPartlyAvailable,
      color: ItemStateColors.dark.of(ItemState.partial).accent,
    ),
    TitleStanding.requested => PosterChip(
      icon: Icons.hourglass_top,
      label: strings.discoverRequested,
    ),
    null => null,
  };
}

class DiscoverCategoryRail extends ConsumerWidget {
  const DiscoverCategoryRail({
    required this.instanceId,
    required this.provider,
    required this.category,
    this.note,
    super.key,
  });

  final String instanceId;

  final DiscoveryProvider provider;

  final DiscoveryCategory category;

  final String? note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final key = (instanceId, category);
    final rail = ref.watch(discoverRailProvider(key));
    final title = discoverRailTitle(strings, category);
    final titles = rail.titles;
    final now = ref.read(clockProvider)();
    final Widget content;
    if (titles == null) {
      content = rail.failure != null && !rail.reading
          ? DiscoverRailFailed(
              title: title,
              note: note,
              failure: rail.failure!,
              onRetry: () => unawaited(
                ref.read(discoverRailProvider(key).notifier).reload(),
              ),
            )
          : DiscoverRailSkeleton(title: title, note: note);
    } else if (titles.isEmpty) {
      content = DiscoverRailEmpty(title: title, note: note);
    } else {
      content = DiscoverTitleRail(
        instanceId: instanceId,
        provider: provider,
        title: title,
        note: note,
        titles: titles,
        readAt: rail.staleSince(now),
        upcoming: _upcoming(category),
        onSeeAll: () => unawaited(
          context.push<void>(provider.categoryRoute(category).location),
        ),
      );
    }
    return Padding(padding: const EdgeInsets.only(top: 16), child: content);
  }
}

class DiscoverTitleRail extends ConsumerWidget {
  const DiscoverTitleRail({
    required this.instanceId,
    required this.provider,
    required this.title,
    required this.titles,
    required this.upcoming,
    this.note,
    this.readAt,
    this.onSeeAll,
    super.key,
  });

  final String instanceId;

  final DiscoveryProvider provider;

  final String title;

  final String? note;

  final List<DiscoveryTitle> titles;

  final DateTime? readAt;

  final bool upcoming;

  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final now = ref.read(clockProvider)();
    final canRequest = _requests(ref) != null;
    final artwork = ref
        .watch(scopeProvider)
        ?.instance(instanceId)
        ?.context
        .artwork;
    return PosterRail(
      title: title,
      note: note,
      itemCount: titles.length,
      readAt: readAt,
      withReason: true,
      onSeeAll: onSeeAll,
      itemBuilder: (context, index, width) {
        final entry = titles[index];
        final reason = discoverReason(
          context,
          entry,
          upcoming: upcoming,
          now: now,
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
          chip: discoverChip(context, entry),
          rating: entry.rating,
          index: index,
          count: titles.length,
          onTap: () => unawaited(_open(context, ref, entry)),
          onLongPress: () => unawaited(
            _quick(context, ref, entry, artwork: artwork, reason: reason),
          ),
          longPressLabel: standingOf(entry) == null && canRequest
              ? strings.discoverQuickActionRequest
              : strings.discoverQuickActionLook,
        );
      },
    );
  }

  RequestProvider? _requests(WidgetRef ref) => ref
      .read(scopeProvider)
      ?.instance(instanceId)
      ?.capability(CapabilityKind.request);

  Future<void> _quick(
    BuildContext context,
    WidgetRef ref,
    DiscoveryTitle title, {
    required ArtworkLoader? artwork,
    required String? reason,
  }) async {
    final requests = _requests(ref);
    final choice = await showDiscoverQuickSheet(
      context,
      title: title,
      instanceId: instanceId,
      artwork: artwork,
      reason: reason,
      canRequest: requests != null,
    );
    if (!context.mounted) return;
    switch (choice) {
      case QuickChoice.open:
        await _open(context, ref, title);
      case QuickChoice.request when requests != null:
        await context.push<void>(
          requests.requestRoute(title, is4k: false).location,
        );
        if (context.mounted) ref.read(discoverReloadProvider.notifier).again();
      case _:
    }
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

class _Heading extends StatelessWidget {
  const _Heading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      title,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      style: CinemaText.railHeading(context),
    ),
  );
}

class DiscoverRailSkeleton extends StatelessWidget {
  const DiscoverRailSkeleton({required this.title, this.note, super.key});

  final String title;

  final String? note;

  @override
  Widget build(BuildContext context) {
    final width = PosterCard.widthFor(MediaQuery.sizeOf(context).width);
    final cinema = CinemaColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: PosterRail.margin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Heading(title: title),
              if (note case final note?) _Note(note),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          container: true,
          label: AppLocalizations.of(context).discoverLoadingShelf(title),
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(left: PosterRail.margin),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                child: Row(
                  children: [
                    for (var i = 0; i < 6; i++)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: PosterCard.gap,
                        ),
                        child: SizedBox(
                          width: width,
                          height: width * 1.5,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: cinema.raised,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class DiscoverRailFailed extends StatelessWidget {
  const DiscoverRailFailed({
    required this.title,
    required this.failure,
    required this.onRetry,
    this.note,
    super.key,
  });

  final String title;

  final String? note;

  final ServiceFailure failure;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PosterRail.margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Heading(title: title),
          if (note case final note?) _Note(note),
          const SizedBox(height: 4),
          Semantics(
            liveRegion: true,
            child: Text(
              strings.discoverRailFailed(title),
              style: CinemaText.reason(context),
            ),
          ),
          Text(
            failureMessage(context, failure),
            style: CinemaText.reason(context),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(
              UiLocalizations.of(context).retry,
              semanticsLabel: strings.discoverRetryShelf(title),
            ),
          ),
        ],
      ),
    );
  }
}

class DiscoverRailEmpty extends StatelessWidget {
  const DiscoverRailEmpty({
    required this.title,
    this.message,
    this.note,
    super.key,
  });

  final String title;

  final String? note;

  final String? message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: PosterRail.margin),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(title: title),
        if (note case final note?) _Note(note),
        const SizedBox(height: 4),
        Text(
          message ?? AppLocalizations.of(context).discoverRailEmpty(title),
          style: CinemaText.reason(context),
        ),
      ],
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: CinemaText.reason(context));
}
