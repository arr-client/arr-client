library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/destinations.dart';
import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/calendar_data.dart';
import '../calendar/calendar_screen.dart';
import '../calendar/calendar_tiles.dart';
import '../calendar/service_answer.dart';
import '../calendar/today.dart';
import 'dashboard/music_rails.dart';
import 'dashboard/music_rails_logic.dart';
import 'home_data.dart';
import 'home_freshness.dart';
import 'home_section.dart';
import 'quiet_service_lines.dart';
import 'rails_data.dart';
import 'refresh_home.dart';
import 'services_strip.dart';
import 'tonight_pick.dart';
import 'tonight_sheet.dart';

class TonightFeed extends ConsumerWidget {
  const TonightFeed({required this.instances, super.key});

  final List<Instance> instances;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final calendar = calendarEventsProvider(upcomingRange(today));
    final events = ref.watch(calendar);
    final added = ref.watch(recentlyAddedProvider);
    final now = ref.read(clockProvider)();
    final read = added == null ? null : withInterruptions(added);
    final scope = ref.watch(scopeProvider);

    ArtworkLoader? artworkOf(String instanceId) =>
        scope?.instance(instanceId)?.context.artwork;

    final tonight = events == null
        ? <FeedEntry<CalendarEvent>>[]
        : tonightEvents(events, today);
    final soon = events == null
        ? <FeedEntry<CalendarEvent>>[]
        : comingSoonEvents(events, today);
    final musicSoon = events == null
        ? <FeedEntry<CalendarEvent>>[]
        : musicComingEvents(events, today);
    final recent = read == null
        ? <FeedEntry<ImportedItem>>[]
        : recentlyAddedImports(read, now);
    final music = read == null
        ? <FeedEntry<ImportedItem>>[]
        : newMusicImports(read, now);
    final shown = [
      tonight,
      soon,
      musicSoon,
      recent,
      music,
    ].any((rail) => rail.isNotEmpty);
    final loading = anyStillLoading(events) || anyStillLoading(read);
    final failed = anyFailedUnread(events) || anyFailedUnread(read);
    final strings = AppLocalizations.of(context);

    final picks = tonightPicks(
      events: pickEvents(events),
      imports: pickImports(read),
      now: now,
    );
    final hero = tonightHero(picks, tonightSeed(today));
    final discoverOffered = Navigation.of(scope).destinations
        .contains(AppDestination.discover);

    void seeCalendar() => unawaited(
      context.push<void>(calendarLocation(CalendarTab.agenda.name)),
    );
    void seeLibrary() =>
        context.go(destinationLocation(AppDestination.library));

    return HomeFreshness(
      child: SafeArea(
        top: false,
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => refreshHome(ref),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverList.list(
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      PosterRail.margin,
                      8,
                      PosterRail.margin,
                      0,
                    ),
                    child: QuietServiceLines(instances: instances),
                  ),
                  if (hero != null)
                    TonightHero(
                      pick: hero,
                      artwork: artworkOf(hero.instanceId),
                      readAt: hero.fromImport
                          ? (read == null ? null : readSince(read))
                          : (events == null ? null : readSince(events)),
                      onOpen: () =>
                          openItem(context, ref, hero.itemRef, hero.title),
                      onMore: () => unawaited(
                        showTonightSheet(
                          context,
                          picks: picks,
                          artworkOf: artworkOf,
                          onOpen: (pick) =>
                              openItem(context, ref, pick.itemRef, pick.title),
                          onDiscover: discoverOffered
                              ? () => context.go(
                                  destinationLocation(AppDestination.discover),
                                )
                              : null,
                        ),
                      ),
                    ),
                  _EventRail(
                    title: strings.homeRailTonight,
                    entries: tonight,
                    answers: events,
                    onSeeAll: seeCalendar,
                    artworkOf: artworkOf,
                    now: now,
                    withTime: true,
                  ),
                  _EventRail(
                    title: strings.homeRailComingSoon,
                    entries: soon,
                    answers: events,
                    onSeeAll: seeCalendar,
                    artworkOf: artworkOf,
                    now: now,
                    withTime: false,
                  ),
                  _ImportRail(
                    title: strings.homeRecentlyAdded,
                    entries: recent,
                    answers: read,
                    onSeeAll: seeLibrary,
                    artworkOf: artworkOf,
                    now: now,
                  ),
                  _ImportRail(
                    title: strings.homeRailNewMusic,
                    entries: music,
                    answers: read,
                    onSeeAll: seeLibrary,
                    artworkOf: artworkOf,
                    now: now,
                    square: true,
                  ),
                  _EventRail(
                    title: strings.homeRailMusicComing,
                    entries: musicSoon,
                    answers: events,
                    onSeeAll: seeCalendar,
                    artworkOf: artworkOf,
                    now: now,
                    withTime: false,
                    square: true,
                  ),
                  if (!shown && loading)
                    const _SkeletonRail()
                  else if (!shown)
                    _EmptyFeed(instances: instances, failed: failed),
                  Padding(
                    padding: EdgeInsets.only(
                      top: 32,
                      bottom: 24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: ServicesStrip(instances: instances),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EventRail extends StatelessWidget {
  const _EventRail({
    required this.title,
    required this.entries,
    required this.answers,
    required this.onSeeAll,
    required this.artworkOf,
    required this.now,
    required this.withTime,
    this.square = false,
  });

  final String title;
  final List<FeedEntry<CalendarEvent>> entries;
  final ServiceAnswers<CalendarEvent>? answers;
  final VoidCallback onSeeAll;
  final ArtworkLoader? Function(String instanceId) artworkOf;
  final DateTime now;
  final bool withTime;
  final bool square;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    return Consumer(
      builder: (context, ref, _) => _RailFrame(
        child: PosterRail(
          title: title,
          itemCount: entries.length,
          readAt: answers == null ? null : readSince(answers!),
          onSeeAll: onSeeAll,
          withReason: true,
          square: square,
          itemBuilder: (context, index, width) {
            final entry = entries[index];
            final event = entry.value;
            return PosterCard(
              key: ValueKey((entry.instanceId, event.itemRef, event.dateKind)),
              kind: event.itemRef.kind,
              images: event.images,
              artwork: artworkOf(entry.instanceId),
              title: event.groupTitle ?? event.title,
              width: width,
              square: square,
              reason: formatCompactWhen(
                context,
                event.date,
                now: now,
                withTime: withTime && event.slot != null,
              ),
              chip: _chipOf(context, event.state),
              index: index,
              count: entries.length,
              onTap: () => openItem(context, ref, event.itemRef, event.title),
            );
          },
        ),
      ),
    );
  }
}

class _ImportRail extends StatelessWidget {
  const _ImportRail({
    required this.title,
    required this.entries,
    required this.answers,
    required this.onSeeAll,
    required this.artworkOf,
    required this.now,
    this.square = false,
  });

  final String title;
  final List<FeedEntry<ImportedItem>> entries;
  final ServiceAnswers<ImportedItem>? answers;
  final VoidCallback onSeeAll;
  final ArtworkLoader? Function(String instanceId) artworkOf;
  final DateTime now;
  final bool square;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    return Consumer(
      builder: (context, ref, _) => _RailFrame(
        child: PosterRail(
          title: title,
          itemCount: entries.length,
          readAt: answers == null ? null : readSince(answers!),
          onSeeAll: onSeeAll,
          withReason: true,
          square: square,
          itemBuilder: (context, index, width) {
            final entry = entries[index];
            final item = entry.value;
            final itemRef = item.itemRef;
            return PosterCard(
              key: ValueKey((
                entry.instanceId,
                index,
                item.importedAt,
                item.title,
              )),
              kind:
                  itemRef?.kind ??
                  (square ? MediaKind.album : MediaKind.series),
              images: item.images,
              artwork: artworkOf(entry.instanceId),
              title: item.title,
              width: width,
              square: square,
              reason: formatCompactWhen(
                context,
                item.importedAt,
                now: now,
                withTime: false,
              ),
              chip: _chipOf(context, ItemState.downloaded),
              index: index,
              count: entries.length,
              onTap: itemRef == null
                  ? null
                  : () => openItem(context, ref, itemRef, item.title),
            );
          },
        ),
      ),
    );
  }
}

PosterChip? _chipOf(BuildContext context, ItemState state) {
  final shown = posterStateOf(state);
  return shown == null ? null : albumChip(context, shown);
}

class _RailFrame extends StatelessWidget {
  const _RailFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(top: 16), child: child);
}

class _SkeletonRail extends StatelessWidget {
  const _SkeletonRail();

  @override
  Widget build(BuildContext context) {
    final width = PosterCard.widthFor(MediaQuery.sizeOf(context).width);
    final cinema = CinemaColors.of(context);
    return Semantics(
      container: true,
      label: UiLocalizations.of(context).loading,
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(PosterRail.margin, 24, 0, 0),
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
    );
  }
}

class _EmptyFeed extends StatelessWidget {
  const _EmptyFeed({required this.instances, required this.failed});

  final List<Instance> instances;

  final bool failed;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final enabled = instances.any((instance) => instance.enabled);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        PosterRail.margin,
        24,
        PosterRail.margin,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              failed ? strings.homeFeedFailedTitle : strings.homeFeedEmptyTitle,
              style: CinemaText.railHeading(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            failed ? strings.homeFeedFailedBody : strings.homeFeedEmptyBody,
            style: CinemaText.reason(context),
          ),
          const SizedBox(height: 8),
          Wrap(
            children: [
              if (enabled)
                TextButton(
                  onPressed: () => unawaited(
                    context.push<void>(
                      calendarLocation(CalendarTab.agenda.name),
                    ),
                  ),
                  child: Text(strings.homeOpenCalendar),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
