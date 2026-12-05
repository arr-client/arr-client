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
import '../../calendar/calendar_look.dart';
import '../../calendar/calendar_screen.dart';
import '../../calendar/calendar_tiles.dart';
import '../../calendar/today.dart';
import '../home_data.dart';
import '../home_section.dart';
import 'dashboard_card.dart';
import 'dashboard_logic.dart';

const _cellWidth = 220.0;

class NowAndNextBlock extends ConsumerWidget {
  const NowAndNextBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final provider = calendarEventsProvider(upcomingRange(today));
    final answers = ref.watch(provider)?.forInstance(instanceId);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final now = ref.read(clockProvider)();
    final slots = nowAndNext([
      for (final answer in answers) ...?answer.value,
    ], now);

    return HomeSection(
      title: strings.dashboardNowAndNext,
      children: [
        ...homeServiceStates(
          context,
          answers,
          onRetry: (id) =>
              unawaited(ref.read(provider.notifier).reload(instanceId: id)),
        ),
        if (slots.isNotEmpty)
          DashboardRail(
            children: [
              for (final slot in slots)
                _AirCell(
                  key: ValueKey(slot.event.itemRef),
                  slot: slot,
                  today: today,
                ),
            ],
          ),
        if (slots.isEmpty && answers.anyRead)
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

class _AirCell extends ConsumerWidget {
  const _AirCell({required this.slot, required this.today, super.key});

  final AirSlot slot;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final event = slot.event;
    final when = slot.onAir
        ? strings.dashboardSince(formatTime(context, event.date))
        : dayOf(event.date) == today
        ? strings.dashboardNextAt(formatTime(context, event.date))
        : strings.dashboardNextOn(
            formatDay(context, dayOf(event.date)),
            formatTime(context, event.date),
          );
    final status = event.status(ref.read(clockProvider)());
    final state = status == null
        ? event.state.stateLabel(UiLocalizations.of(context))
        : status.label(strings);
    final tone = status?.tone(context) ?? event.state.tone(context);
    return DashboardCard(
      tone: tone,
      width: _cellWidth,
      label: strings.dashboardCardLabel(event.title, when, state),
      onTap: () => openItem(context, ref, event.itemRef, event.title),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: StateAccent.barWidth,
            ),
            child: EpisodeThumbnail(
              instanceId: event.itemRef.instanceId,
              images: event.images,
              title: event.title,
              width: _cellWidth - StateAccent.barWidth,
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: StateAccent.barWidth,
            ),
            child: DashboardRibbon(
              tone: slot.onAir
                  ? CalendarStatus.onAir.tone(context)
                  : ItemState.unreleased.tone(context),
              icon: slot.onAir
                  ? CalendarStatus.onAir.icon
                  : ItemState.unreleased.stateIcon,
              text: when,
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              12 + StateAccent.barWidth,
              8,
              12,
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
              12 + StateAccent.barWidth,
              4,
              12,
              12,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: status == null
                  ? ItemStateLine(event.state)
                  : StatusChip(status),
            ),
          ),
        ],
      ),
    );
  }
}
