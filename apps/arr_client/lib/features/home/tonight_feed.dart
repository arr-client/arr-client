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
import '../discover/saved_titles_rail.dart';
import '../library/library_tiles.dart' show libraryHeroTag;
import 'coming_data.dart';
import 'coming_rail.dart';
import 'dashboard/music_rails.dart';
import 'dashboard/music_rails_logic.dart';
import 'explore_chips.dart';
import 'home_data.dart';
import 'home_freshness.dart';
import 'home_section.dart';
import 'home_trending.dart';
import 'library_numbers.dart';
import 'library_suggestions.dart';
import 'new_since_data.dart';
import 'new_since_rail.dart';
import 'quiet_home.dart';
import 'quiet_service_lines.dart';
import 'rails_data.dart';
import 'refresh_home.dart';
import 'services_strip.dart';
import 'tonight_pick.dart';
import 'tonight_request.dart';
import 'tonight_sheet.dart';
import 'widget_publisher.dart';

class TonightFeed extends ConsumerWidget {
  const TonightFeed({required this.instances, this.tonightVisit, super.key});

  final List<Instance> instances;

  final String? tonightVisit;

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
    final baseline = ref.watch(newSinceProvider.select((s) => s.baseline));
    final since = newSinceStart(baseline, now);
    final arrived = read == null
        ? <ImportGroup>[]
        : newSinceGroups(read, baseline, now);
    final recent = read == null
        ? <ImportGroup>[]
        : withoutArrived(recentlyAddedGroups(read, now), arrived);
    final music = read == null ? <ImportGroup>[] : newMusicGroups(read, now);
    final coming = ref.watch(comingProvider).titles;
    final shown =
        coming.isNotEmpty ||
        [
          arrived,
          tonight,
          soon,
          musicSoon,
          recent,
          music,
        ].any((rail) => rail.isNotEmpty);
    final loading = anyStillLoading(events) || anyStillLoading(read);
    final quiet = !shown && !loading;
    final held = quiet ? ref.watch(libraryHeldProvider) : null;
    final failure = quiet ? firstFeedFailure(events, read) : null;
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
    final libraryOffered =
        scope
            ?.providers(CapabilityKind.library)
            .any(
              (found) =>
                  found.$2.itemKind == MediaKind.movie ||
                  found.$2.itemKind == MediaKind.series,
            ) ??
        false;
    void openSheet(TonightSource source) => unawaited(
      showTonightSheet(
        context,
        picks: picks,
        source: source,
        seed: tonightSeed(today),
        onLibrary: seeLibrary,
        artworkOf: artworkOf,
        onOpen: (pick) => openItem(context, ref, pick.itemRef, pick.title),
        onDiscover: discoverOffered
            ? () => context.go(destinationLocation(AppDestination.discover))
            : null,
      ),
    );

    void openTonight() {
      if (hero != null) {
        openSheet(TonightSource.fresh);
      } else if (libraryOffered) {
        openSheet(TonightSource.library);
      }
    }

    return WidgetPublisher(
      pick: hero,
      settled: !loading,
      artwork: hero == null ? null : artworkOf(hero.instanceId),
      child: TonightRequest(
        visit: tonightVisit,
        ready: !loading,
        open: openTonight,
        child: NewSinceWatcher(
          child: HomeFreshness(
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
                          padding: EdgeInsetsDirectional.fromSTEB(
                            pageMargin(context),
                            8,
                            pageMargin(context),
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
                            onOpen: () => openItem(
                              context,
                              ref,
                              hero.itemRef,
                              hero.title,
                            ),
                            onMore: () => openSheet(TonightSource.fresh),
                          )
                        else if (!loading && libraryOffered)
                          TonightLibraryButton(
                            onPressed: () => openSheet(TonightSource.library),
                          ),
                        if (since != null)
                          NewSinceRail(
                            groups: arrived,
                            since: since,
                            now: now,
                            atLeast:
                                arrived.length == feedRailLimit ||
                                (read != null && arrivedMayBeMore(read)),
                            artworkOf: artworkOf,
                            onOpen: (target, title) =>
                                openItem(context, ref, target, title),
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
                        const ComingRail(),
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
                          QuietHome(
                            instances: instances,
                            failure: failure,
                            suggestions: librarySuggestions(
                              held,
                              tonightSeed(today),
                            ),
                            artworkOf: artworkOf,
                            discoverOffered: discoverOffered,
                          ),
                        const SavedTitlesRail(),
                        const HomeTrending(),
                        const HomeExplore(),
                        const LibraryNumbersCard(),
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
              heroTag: libraryHeroTag(event.itemRef),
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
  final List<ImportGroup> entries;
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
            final group = entries[index];
            final entry = group.latest;
            final item = entry.value;
            final target = group.target;
            final when = formatCompactWhen(
              context,
              item.importedAt,
              now: now,
              withTime: false,
            );
            final strings = AppLocalizations.of(context);
            return PosterCard(
              key: ValueKey((
                entry.instanceId,
                index,
                item.importedAt,
                group.title,
              )),
              kind: group.kind ?? (square ? MediaKind.album : MediaKind.series),
              images: item.images,
              artwork: artworkOf(entry.instanceId),
              title: group.title,
              width: width,
              square: square,
              reason: !group.several
                  ? when
                  : group.atLeast
                  ? strings.homeAddedEpisodesAtLeast(group.count)
                  : strings.homeAddedEpisodes(group.count),
              spokenReason: !group.several
                  ? null
                  : group.atLeast
                  ? strings.homeAddedEpisodesAtLeastSpoken(group.count, when)
                  : strings.homeAddedEpisodesSpoken(group.count, when),
              chip: _chipOf(context, ItemState.downloaded),
              index: index,
              count: entries.length,
              onTap: target == null
                  ? null
                  : () => openItem(context, ref, target, group.openTitle),
              heroTag: target == null ? null : libraryHeroTag(target),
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
          padding: EdgeInsetsDirectional.only(
            start: pageMargin(context),
            top: SectionSpacing.betweenSections,
          ),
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
