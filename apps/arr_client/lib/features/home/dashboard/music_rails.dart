library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/navigation/destinations.dart';
import '../../../app/navigation/locations.dart';
import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../calendar/calendar_data.dart';
import '../../calendar/calendar_screen.dart';
import '../../calendar/calendar_tiles.dart';
import '../../calendar/service_answer.dart';
import '../../calendar/today.dart';
import '../home_data.dart';
import '../home_section.dart';
import 'movie_logic.dart';
import 'music_rails_logic.dart';

PosterChip albumChip(BuildContext context, ItemState state) => PosterChip(
  icon: state.stateIcon,
  label: state.stateLabel(UiLocalizations.of(context)),
  color: ItemStateColors.dark.of(state).accent,
);

List<Widget> _retries(
  BuildContext context,
  List<({String id, String name})> stale,
  void Function(String instanceId) onRetry,
) => [
  for (final service in stale)
    Align(
      key: ValueKey(('retry', service.id)),
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 8),
        child: TextButton(
          onPressed: () => onRetry(service.id),
          child: Text(
            UiLocalizations.of(context).retry,
            semanticsLabel: AppLocalizations.of(context)
                .calendarRetryService(service.name),
          ),
        ),
      ),
    ),
];

class MusicNewRail extends ConsumerWidget {
  const MusicNewRail({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final answers = ref.watch(recentlyAddedProvider)?.forInstance(instanceId);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final now = ref.read(clockProvider)();
    final read = withInterruptions(answers);
    final albums = newAlbums([for (final a in read) ...?a.value], now);
    final unread = unreadOnly(read);
    if (albums.isEmpty && unread.isEmpty) return const SliverToBoxAdapter();
    final artwork = ref
        .watch(scopeProvider)
        ?.instance(instanceId)
        ?.context
        .artwork;
    return _RailSection(
      title: strings.dashboardNewForYou,
      itemCount: albums.length,
      readAt: readSince(read),
      states: [
        ...homeServiceStates(
          context,
          unread,
          onRetry: (id) => unawaited(
            ref.read(recentlyAddedProvider.notifier).reload(instanceId: id),
          ),
        ),
        ..._retries(
          context,
          staleServices(read),
          (id) => unawaited(
            ref.read(recentlyAddedProvider.notifier).reload(instanceId: id),
          ),
        ),
        ...partialImportNotes(context, answers, [
          for (final answer in answers)
            ServiceAnswer(
              instanceId: answer.instanceId,
              name: answer.name,
              loading: answer.loading,
              value: albums,
            ),
        ]),
      ],
      onSeeAll: () => context.go(destinationLocation(AppDestination.library)),
      itemBuilder: (context, index, width) {
        final item = albums[index];
        final itemRef = item.itemRef;
        return PosterCard(
          key: ValueKey((index, item.importedAt, item.title)),
          kind: MediaKind.album,
          images: item.images,
          artwork: artwork,
          title: item.title,
          width: width,
          square: true,
          reason: formatCompactWhen(
            context,
            item.importedAt,
            now: now,
            withTime: false,
          ),
          chip: albumChip(context, ItemState.downloaded),
          index: index,
          count: albums.length,
          onTap: itemRef == null
              ? null
              : () => openItem(context, ref, itemRef, item.title),
        );
      },
    );
  }
}

class MusicComingRail extends ConsumerWidget {
  const MusicComingRail({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final provider = calendarEventsProvider(upcomingRange(today));
    final answers = ref.watch(provider)?.forInstance(instanceId);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final now = ref.read(clockProvider)();
    final releases = comingSoon([for (final a in answers) ...?a.value], today);
    final unread = unreadOnly(answers);
    if (releases.isEmpty && unread.isEmpty) return const SliverToBoxAdapter();
    final artwork = ref
        .watch(scopeProvider)
        ?.instance(instanceId)
        ?.context
        .artwork;
    return _RailSection(
      title: strings.musicComingSoon,
      itemCount: releases.length,
      readAt: readSince(answers),
      states: [
        ...homeServiceStates(
          context,
          unread,
          onRetry: (id) =>
              unawaited(ref.read(provider.notifier).reload(instanceId: id)),
        ),
        ..._retries(
          context,
          staleServices(answers),
          (id) => unawaited(ref.read(provider.notifier).reload(instanceId: id)),
        ),
      ],
      onSeeAll: () => unawaited(
        context.push<void>(calendarLocation(CalendarTab.agenda.name)),
      ),
      itemBuilder: (context, index, width) {
        final event = releases[index];
        return PosterCard(
          key: ValueKey((event.itemRef, event.dateKind)),
          kind: MediaKind.album,
          images: event.images,
          artwork: artwork,
          title: event.title,
          width: width,
          square: true,
          reason: formatCompactWhen(
            context,
            event.date,
            now: now,
            withTime: false,
          ),
          chip: albumChip(context, releaseState(event, today)),
          index: index,
          count: releases.length,
          onTap: () => openItem(context, ref, event.itemRef, event.title),
        );
      },
    );
  }
}

class _RailSection extends StatelessWidget {
  const _RailSection({
    required this.title,
    required this.itemCount,
    required this.itemBuilder,
    required this.states,
    required this.onSeeAll,
    this.readAt,
  });

  final String title;

  final int itemCount;

  final PosterRailItem itemBuilder;

  final List<Widget> states;

  final VoidCallback onSeeAll;

  final DateTime? readAt;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        if (itemCount > 0)
          PosterRail(
            title: title,
            itemCount: itemCount,
            itemBuilder: itemBuilder,
            onSeeAll: onSeeAll,
            readAt: readAt,
            withReason: true,
            square: true,
          )
        else
          HomeSubheading(title),
        ...states,
      ],
    ),
  );
}
