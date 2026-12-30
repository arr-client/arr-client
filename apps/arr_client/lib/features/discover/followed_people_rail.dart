library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/today.dart';
import 'discover_quick_press.dart';
import 'discover_rail_view.dart';
import 'discover_rails_data.dart';
import 'followed_people_data.dart';

const followedHeadingLines = 6;

const followedListFrom = 1.25;

const followedListShown = 10;

const followedRowPoster = 56.0;

const followedRowMinHeight = 48.0;

int followedExtraLines({required bool shared}) => shared ? 9 : 1;

class FollowedPeopleRail extends ConsumerWidget {
  const FollowedPeopleRail({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(scopeProvider);
    final followed = ref.watch(followedPeopleProvider).people;
    if (followed.isEmpty) return const SizedBox.shrink();
    (ActiveInstance, DiscoveryProvider)? source;
    for (final candidate
        in scope?.providers(CapabilityKind.discovery) ??
            const <(ActiveInstance, DiscoveryProvider)>[]) {
      if (candidate.$2 is PersonCreditsRead) {
        source = candidate;
        break;
      }
    }
    if (source == null) return const SizedBox.shrink();
    final (active, provider) = source;
    final now = ref.read(clockProvider)();
    final reads = <(FollowedPerson, List<DiscoveryTitle>)>[];
    for (final person in followed.take(followedPeopleRailLimit)) {
      final titles = ref
          .watch(followedCreditsProvider((active.instance.id, person.id)))
          .value;
      if (titles != null) reads.add((person, titles));
    }
    final picks = followedPicks(reads, now: now);
    if (picks.isEmpty) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final shared = picks.any((pick) => pick.people.length > 1);
    final lines = followedExtraLines(shared: shared);
    final list = scale >= followedListFrom;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: list
          ? _FollowedList(
              picks: picks.take(followedListShown).toList(),
              instanceId: active.instance.id,
              provider: provider,
              artwork: active.context.artwork,
              now: now,
            )
          : PosterRail(
              title: strings.followedRailTitle,
              note: strings.followedRailNote,
              itemCount: picks.length,
              withReason: true,
              titleLines: followedHeadingLines,
              extraReasonLines: lines,
              itemBuilder: (context, index, width) => _FollowedTile(
                key: ValueKey((
                  'followed',
                  picks[index].title.mediaType,
                  picks[index].title.tmdbId,
                )),
                pick: picks[index],
                index: index,
                count: picks.length,
                width: width,
                instanceId: active.instance.id,
                provider: provider,
                artwork: active.context.artwork,
                now: now,
                extraLines: lines,
              ),
            ),
    );
  }
}

class _Words {
  const _Words({this.base, this.shared});

  final String? base;

  final String? shared;

  String get spoken => [?base, ?shared].join(', ');

  String get stacked => [?base, ?shared].join('\n');
}

_Words _wordsOf(BuildContext context, FollowedPick pick, DateTime now) {
  final strings = AppLocalizations.of(context);
  return _Words(
    base: discoverReason(
      context,
      pick.title,
      upcoming: releasesAfter(pick.title, now),
      now: now,
    ),
    shared: pick.people.length > 1
        ? strings.followedWithPeople(pick.people.length)
        : null,
  );
}

Future<void> _openTitle(
  BuildContext context,
  WidgetRef ref,
  DiscoveryProvider provider,
  DiscoveryTitle title,
) async {
  await context.push<void>(provider.detailRoute(title).location);
  if (context.mounted) ref.read(discoverReloadProvider.notifier).again();
}

class _FollowedTile extends ConsumerWidget {
  const _FollowedTile({
    required this.pick,
    required this.index,
    required this.count,
    required this.width,
    required this.instanceId,
    required this.provider,
    required this.artwork,
    required this.now,
    required this.extraLines,
    super.key,
  });

  final FollowedPick pick;

  final int index;

  final int count;

  final double width;

  final String instanceId;

  final DiscoveryProvider provider;

  final ArtworkLoader? artwork;

  final DateTime now;

  final int extraLines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = pick.title;
    final words = _wordsOf(context, pick, now);
    final press = discoverQuickPress(
      context,
      ref,
      instanceId: instanceId,
      title: title,
      artwork: artwork,
      reason: words.spoken,
      onOpen: () => _openTitle(context, ref, provider, title),
      onRequested: () => ref.read(discoverReloadProvider.notifier).again(),
    );
    return PosterCard(
      kind: title.mediaType == DiscoveryMediaType.movie
          ? MediaKind.movie
          : MediaKind.series,
      images: [?title.poster],
      artwork: artwork,
      title: title.title,
      width: width,
      reason: words.stacked,
      spokenReason: words.spoken,
      chip: discoverChip(context, title),
      rating: title.rating,
      index: index,
      count: count,
      extraReasonLines: extraLines,
      onTap: () => unawaited(_openTitle(context, ref, provider, title)),
      onLongPress: press.onLongPress,
      longPressLabel: press.longPressLabel,
    );
  }
}

class _FollowedList extends ConsumerWidget {
  const _FollowedList({
    required this.picks,
    required this.instanceId,
    required this.provider,
    required this.artwork,
    required this.now,
  });

  final List<FollowedPick> picks;

  final String instanceId;

  final DiscoveryProvider provider;

  final ArtworkLoader? artwork;

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final margin = pageMargin(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: ui.posterRailLabel(strings.followedRailTitle, picks.length),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsetsDirectional.symmetric(horizontal: margin),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeading(
                  strings.followedRailTitle,
                  maxLines: followedHeadingLines,
                ),
                Text(
                  strings.followedRailNote,
                  style: CinemaText.reason(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: SectionSpacing.headingToContent),
          for (final (index, pick) in picks.indexed)
            _FollowedRow(
              key: ValueKey((
                'followed',
                pick.title.mediaType,
                pick.title.tmdbId,
              )),
              pick: pick,
              index: index,
              count: picks.length,
              instanceId: instanceId,
              provider: provider,
              artwork: artwork,
              now: now,
            ),
        ],
      ),
    );
  }
}

class _FollowedRow extends ConsumerWidget {
  const _FollowedRow({
    required this.pick,
    required this.index,
    required this.count,
    required this.instanceId,
    required this.provider,
    required this.artwork,
    required this.now,
    super.key,
  });

  final FollowedPick pick;

  final int index;

  final int count;

  final String instanceId;

  final DiscoveryProvider provider;

  final ArtworkLoader? artwork;

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ui = UiLocalizations.of(context);
    final title = pick.title;
    final words = _wordsOf(context, pick, now);
    final chip = discoverChip(context, title);
    final press = discoverQuickPress(
      context,
      ref,
      instanceId: instanceId,
      title: title,
      artwork: artwork,
      reason: words.spoken,
      onOpen: () => _openTitle(context, ref, provider, title),
      onRequested: () => ref.read(discoverReloadProvider.notifier).again(),
    );
    final open = unawaited;
    final label = [
      title.title,
      ?chip?.label,
      if (words.spoken.isNotEmpty) words.spoken,
      ui.posterCardPosition(index + 1, count),
    ].join(ui.posterCardSeparator);
    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: () => open(_openTitle(context, ref, provider, title)),
      onLongPress: press.onLongPress,
      customSemanticsActions: {
        CustomSemanticsAction(label: press.longPressLabel): press.onLongPress,
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: followedRowMinHeight),
        child: InkWell(
          onTap: () => open(_openTitle(context, ref, provider, title)),
          onLongPress: press.onLongPress,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: pageMargin(context),
              vertical: 4,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: SizedBox(
                    width: followedRowPoster,
                    child: ArtworkPoster(
                      kind: title.mediaType == DiscoveryMediaType.movie
                          ? MediaKind.movie
                          : MediaKind.series,
                      images: [?title.poster],
                      artwork: artwork,
                      width: followedRowPoster,
                      title: title.title,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title.title, style: CinemaText.cardTitle(context)),
                      if (words.base case final base?)
                        Text(base, style: CinemaText.reason(context)),
                      if (words.shared case final shared?)
                        Text(shared, style: CinemaText.reason(context)),
                      if (chip != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              Icon(chip.icon, size: 16, color: chip.color),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  chip.label,
                                  style: CinemaText.reason(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
