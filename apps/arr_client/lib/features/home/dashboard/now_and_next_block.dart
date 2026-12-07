library;

import 'dart:async';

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
    final now = ref.read(clockProvider)();
    final since = formatTime(context, event.date);
    final when = slot.onAir
        ? strings.dashboardSince(since)
        : formatCompactWhen(context, event.date, now: now);
    final spoken = slot.onAir
        ? strings.dashboardSince(since)
        : formatSpokenWhen(context, event.date);
    final status = event.status(now);
    final state = event.state;
    final tone = status?.tone(context) ?? state.tone(context);
    final word =
        status?.label(strings) ?? state.stateLabel(UiLocalizations.of(context));
    final needsWord = status?.needsWord ?? state.needsWord;
    return StateCard(
      tone: tone,
      width: _cellWidth,
      label: strings.dashboardCardLabel(event.title, spoken, word),
      onTap: () => openItem(context, ref, event.itemRef, event.title),
      title: event.title,
      when: when,
      thumbnail: EpisodeThumbnail(
        instanceId: event.itemRef.instanceId,
        images: event.images,
        title: event.title,
        width: _cellWidth - StateAccent.barWidth,
      ),
      badge:
          status?.badge(context, announce: false) ??
          StateBadge.item(context, state, announce: false),
      word: needsWord
          ? (status == null ? ItemStateLine(state) : StatusChip(status))
          : null,
    );
  }
}
