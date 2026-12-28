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
import '../library/library_request.dart';
import 'dashboard/music_rails.dart';
import 'dashboard/music_rails_logic.dart';
import 'home_data.dart';
import 'home_section.dart';
import 'library_suggestions.dart';
import 'rails_data.dart';
import 'service_browse_logic.dart';
import 'service_library_shelf.dart';
import 'tonight_pick.dart';
import 'tonight_sheet.dart';

typedef ServiceChip = (IconData, String, VoidCallback);

class ServiceBrowse extends ConsumerWidget {
  const ServiceBrowse({
    required this.instanceId,
    required this.category,
    required this.chips,
    required this.onMore,
    super.key,
  });

  final String instanceId;

  final ModuleCategory category;

  final List<ServiceChip> chips;

  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final now = ref.read(clockProvider)();
    final events = ref
        .watch(calendarEventsProvider(upcomingRange(today)))
        ?.forInstance(instanceId);
    final added = ref.watch(recentlyAddedProvider)?.forInstance(instanceId);
    final read = added == null ? null : withInterruptions(added);
    final shelf = ref.watch(libraryShelfProvider(instanceId));
    final active = ref.watch(
      scopeProvider.select((scope) => scope?.instance(instanceId)),
    );
    final artwork = active?.context.artwork;
    final music = category == ModuleCategory.music;
    final series = category == ModuleCategory.series;

    final hero = serviceHero(
      events: events,
      imports: read,
      now: now,
      today: today,
      artwork: artwork,
    );
    final week = events == null
        ? const <FeedEntry<CalendarEvent>>[]
        : thisWeekEvents(events, today);
    final recent = read == null
        ? const <ImportGroup>[]
        : serviceAdded(read, now, music: music);
    final cutShort = [
      for (final answer in read ?? const <ServiceAnswer<ImportedItem>>[])
        if (answer.value case final RecentImports imports
            when imports.partial && !answer.loading)
          answer,
    ];
    final recentNote = music && cutShort.isNotEmpty && recent.isNotEmpty
        ? strings.homeLatestAlbums(recent.length)
        : null;
    final next = series && events != null
        ? nextUpEvents(events, now)
        : const <FeedEntry<CalendarEvent>>[];
    final shelved = [
      for (final answer in shelf ?? const <ServiceAnswer<SavedItem>>[])
        ...?answer.value,
    ];

    void seeCalendar() => unawaited(
      context.push<void>(calendarLocation(CalendarTab.agenda.name)),
    );
    final libraryKind = shelved.firstOrNull?.item.ref.kind;
    final shelfKind = libraryKind ?? _kindOf(category);

    void seeLibrary() {
      ref
          .read(libraryRequestProvider.notifier)
          .open(kind: shelfKind, instanceId: instanceId);
      context.go(destinationLocation(AppDestination.library));
    }

    List<TonightPick> heroPicks() => [
      for (final pick in tonightPicks(
        events: pickEvents(events),
        imports: pickImports(read),
        now: now,
      ))
        if (pickHasArtwork(pick, artwork)) pick,
    ];

    void moreHero() => unawaited(
      showTonightSheet(
        context,
        picks: heroPicks(),
        source: TonightSource.fresh,
        seed: tonightSeed(today),
        onLibrary: seeLibrary,
        artworkOf: (_) => artwork,
        onOpen: (pick) => openItem(context, ref, pick.itemRef, pick.title),
      ),
    );

    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hero != null)
            TonightHero(
              pick: hero,
              artwork: artwork,
              readAt: hero.fromImport
                  ? (read == null ? null : readSince(read))
                  : (events == null ? null : readSince(events)),
              onOpen: () => openItem(context, ref, hero.itemRef, hero.title),
              onMore: moreHero,
            ),
          ServiceChips(chips: chips, onMore: onMore),
          _EventRail(
            title: strings.serviceRailThisWeek,
            entries: week,
            answers: events,
            onSeeAll: seeCalendar,
            artwork: artwork,
            now: now,
            withTime: true,
            square: music,
          ),
          _ImportRail(
            title: strings.homeRecentlyAdded,
            entries: recent,
            answers: read,
            onSeeAll: seeLibrary,
            artwork: artwork,
            now: now,
            square: music,
            note: recentNote,
          ),
          _EventRail(
            title: strings.serviceRailNextUp,
            entries: next,
            answers: events,
            onSeeAll: seeCalendar,
            artwork: artwork,
            now: now,
            withTime: true,
            square: false,
          ),
          _ShelfRail(
            title: strings.serviceRailLibrary,
            items: shelved,
            answers: shelf,
            onSeeAll: seeLibrary,
            artwork: artwork,
            now: now,
            square: music,
          ),
        ],
      ),
    );
  }
}

class ServiceReadNotices extends ConsumerWidget {
  const ServiceReadNotices({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final added = ref.watch(recentlyAddedProvider)?.forInstance(instanceId);
    if (added == null || added.isEmpty) return const SliverToBoxAdapter();
    final strings = AppLocalizations.of(context);
    final read = withInterruptions(added);
    void retry(String id) => unawaited(
      ref.read(recentlyAddedProvider.notifier).reload(instanceId: id),
    );
    final states = [
      ...homeServiceStates(context, [
        for (final answer in read)
          if (answer.value == null || answer.failure == null) answer,
      ], onRetry: retry),
      for (final answer in read)
        if (answer.value != null &&
            answer.failure != null &&
            answer.fetchedAt != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: PosterRail.margin),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    failureMessage(context, answer.failure!),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                TextButton(
                  onPressed: () => retry(answer.instanceId),
                  child: Text(
                    UiLocalizations.of(context).retry,
                    semanticsLabel: strings.calendarRetryService(answer.name),
                  ),
                ),
              ],
            ),
          ),
    ];
    if (states.isEmpty) return const SliverToBoxAdapter();
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: states,
      ),
    );
  }
}

MediaKind _kindOf(ModuleCategory category) => switch (category) {
  ModuleCategory.movies => MediaKind.movie,
  ModuleCategory.music => MediaKind.artist,
  ModuleCategory.books => MediaKind.book,
  _ => MediaKind.series,
};

class ServiceChips extends StatelessWidget {
  const ServiceChips({required this.chips, required this.onMore, super.key});

  final List<ServiceChip> chips;

  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final more = onMore;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        PosterRail.margin,
        8,
        PosterRail.margin,
        0,
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (icon, label, onTap) in chips)
            _ChipButton(
              key: ValueKey(('chip', label)),
              icon: icon,
              label: label,
              onPressed: onTap,
            ),
          if (more != null)
            _ChipButton(
              key: const ValueKey(('chip', 'more')),
              icon: Icons.more_horiz,
              label: strings.serviceChipMore,
              onPressed: more,
            ),
        ],
      ),
    );
  }
}

class _ChipButton extends StatelessWidget {
  const _ChipButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    super.key,
  });

  final IconData icon;

  final String label;

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.tonalIcon(
    style: FilledButton.styleFrom(
      minimumSize: const Size(48, 48),
      tapTargetSize: MaterialTapTargetSize.padded,
    ),
    icon: ExcludeSemantics(child: Icon(icon)),
    label: Text(label),
    onPressed: onPressed,
  );
}

class _RailFrame extends StatelessWidget {
  const _RailFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(top: 16), child: child);
}

PosterChip? _chipOf(BuildContext context, ItemState state) {
  final shown = posterStateOf(state);
  return shown == null ? null : albumChip(context, shown);
}

class _EventRail extends StatelessWidget {
  const _EventRail({
    required this.title,
    required this.entries,
    required this.answers,
    required this.onSeeAll,
    required this.artwork,
    required this.now,
    required this.withTime,
    required this.square,
  });

  final String title;
  final List<FeedEntry<CalendarEvent>> entries;
  final ServiceAnswers<CalendarEvent>? answers;
  final VoidCallback onSeeAll;
  final ArtworkLoader? artwork;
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
              artwork: artwork,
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
    required this.artwork,
    required this.now,
    required this.square,
    this.note,
  });

  final String? note;
  final String title;
  final List<ImportGroup> entries;
  final ServiceAnswers<ImportedItem>? answers;
  final VoidCallback onSeeAll;
  final ArtworkLoader? artwork;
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
          note: note,
          itemBuilder: (context, index, width) {
            final group = entries[index];
            final entry = group.latest;
            final item = entry.value;
            final target = group.target;
            final strings = AppLocalizations.of(context);
            final when = formatCompactWhen(
              context,
              item.importedAt,
              now: now,
              withTime: false,
            );
            return PosterCard(
              key: ValueKey((
                entry.instanceId,
                index,
                item.importedAt,
                group.title,
              )),
              kind: group.kind ?? (square ? MediaKind.album : MediaKind.series),
              images: item.images,
              artwork: artwork,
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
            );
          },
        ),
      ),
    );
  }
}

class _ShelfRail extends StatelessWidget {
  const _ShelfRail({
    required this.title,
    required this.items,
    required this.answers,
    required this.onSeeAll,
    required this.artwork,
    required this.now,
    required this.square,
  });

  final String title;
  final List<SavedItem> items;
  final ServiceAnswers<SavedItem>? answers;
  final VoidCallback onSeeAll;
  final ArtworkLoader? artwork;
  final DateTime now;
  final bool square;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final readAt = items
        .map((saved) => saved.readAt)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final stale = now.difference(readAt) > librarySuggestionStale;
    return Consumer(
      builder: (context, ref, _) => _RailFrame(
        child: PosterRail(
          title: title,
          itemCount: items.length,
          readAt: stale ? readAt : null,
          onSeeAll: onSeeAll,
          square: square,
          itemBuilder: (context, index, width) {
            final item = items[index].item;
            return PosterCard(
              key: ValueKey(('shelf', item.ref)),
              kind: item.ref.kind,
              images: item.images,
              artwork: artwork,
              title: item.title,
              width: width,
              square: square,
              detail: item.year?.toString(),
              chip: _chipOf(context, item.state),
              index: index,
              count: items.length,
              onTap: () => openItem(context, ref, item.ref, item.title),
            );
          },
        ),
      ),
    );
  }
}
