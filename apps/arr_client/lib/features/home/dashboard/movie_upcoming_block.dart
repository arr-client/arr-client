library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/navigation/locations.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../artwork/row_thumbnail.dart';
import '../../calendar/calendar_data.dart';
import '../../calendar/calendar_screen.dart';
import '../../calendar/calendar_tiles.dart';
import '../../calendar/today.dart';
import '../home_data.dart';
import '../home_section.dart';
import 'dashboard_card.dart';
import 'movie_logic.dart';

const _cardWidth = 128.0;

class MovieUpcomingBlock extends ConsumerWidget {
  const MovieUpcomingBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final provider = calendarEventsProvider(upcomingRange(today));
    final answers = ref.watch(provider)?.forInstance(instanceId);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final releases = upcomingReleases([
      for (final answer in answers) ...?answer.value,
    ], today);
    return HomeSection(
      title: strings.movieDashUpcoming,
      children: [
        ...homeServiceStates(
          context,
          answers,
          onRetry: (id) =>
              unawaited(ref.read(provider.notifier).reload(instanceId: id)),
        ),
        if (releases.isNotEmpty)
          DashboardRail(
            children: [
              for (final event in releases)
                _ReleaseCard(
                  key: ValueKey((event.itemRef, event.dateKind)),
                  event: event,
                  today: today,
                ),
            ],
          ),
        if (releases.isEmpty && answers.anyRead)
          HomeNote(
            answers.allRead
                ? strings.homeNothingUpcoming(upcomingDays)
                : strings.calendarNothingKnown,
          ),
        HomeSectionLink(
          label: strings.homeOpenCalendar,
          onPressed: () => unawaited(
            context.push<void>(calendarLocation(CalendarTab.agenda.name)),
          ),
        ),
      ],
    );
  }
}

class _ReleaseCard extends ConsumerWidget {
  const _ReleaseCard({required this.event, required this.today, super.key});

  final CalendarEvent event;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final kind = releaseKindLabel(strings, event.dateKind) ?? '';
    final when = strings.movieDashReleaseOn(
      kind,
      formatDay(context, dayOf(event.date)),
    );
    final state = releaseState(event, today);
    final tone = state.tone(context);
    return DashboardCard(
      tone: tone,
      width: _cardWidth,
      label: strings.dashboardCardLabel(
        event.title,
        when,
        state.stateLabel(UiLocalizations.of(context)),
      ),
      onTap: () => openItem(context, ref, event.itemRef, event.title),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: StateAccent.barWidth,
            ),
            child: PosterThumbnail(
              instanceId: event.itemRef.instanceId,
              kind: MediaKind.movie,
              images: event.images,
              title: event.title,
              width: _cardWidth - StateAccent.barWidth,
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: StateAccent.barWidth,
            ),
            child: DashboardRibbon(
              tone: ItemState.unreleased.tone(context),
              icon: ItemState.unreleased.stateIcon,
              text: when,
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              8 + StateAccent.barWidth,
              8,
              8,
              4,
            ),
            child: Text(
              event.title,
              style: Theme.of(context).textTheme.titleSmall,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              8 + StateAccent.barWidth,
              4,
              8,
              12,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: ItemStateLine(state),
            ),
          ),
        ],
      ),
    );
  }
}
