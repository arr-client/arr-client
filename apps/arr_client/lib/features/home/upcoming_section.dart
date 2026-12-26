import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/calendar_data.dart';
import '../calendar/calendar_screen.dart';
import '../calendar/calendar_tiles.dart';
import '../calendar/merge.dart';
import '../calendar/today.dart';
import 'home_data.dart';
import 'home_section.dart';

class UpcomingSection extends ConsumerWidget {
  const UpcomingSection({this.instanceId, super.key});

  final String? instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final provider = calendarEventsProvider(upcomingRange(today));
    final answers = ref.watch(provider)?.forInstance(instanceId);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();

    final tomorrow = addDays(today, 1);
    String heading(DateTime day) {
      final date = formatDay(context, day);
      if (!showRelativeDates(context)) return date;
      if (day == today) return strings.calendarTodayDate(date);
      if (day == tomorrow) return strings.calendarTomorrowDate(date);
      return date;
    }

    final (capped, left) = capEachService<CalendarEvent>(
      answers,
      (answer) => [
        for (final MapEntry(key: day, value: releases) in releasesByDay([
          answer,
        ]).entries)
          if (!day.isBefore(today))
            for (final release in releases) release.event,
      ],
    );
    final releases = [
      for (final MapEntry(key: day, value: releases) in releasesByDay(
        capped,
      ).entries)
        for (final release in releases) (day, release),
    ];

    return HomeSection(
      title: strings.homeUpcoming,
      children: [
        ...homeServiceStates(
          context,
          answers,
          onRetry: (id) =>
              unawaited(ref.read(provider.notifier).reload(instanceId: id)),
        ),
        for (final (index, (day, release)) in releases.indexed) ...[
          if (index == 0 || releases[index - 1].$1 != day)
            HomeSubheading(heading(day)),
          ReleaseTile(
            release: release,
            showService: answers.length > 1,
            swipe: true,
          ),
        ],
        if (releases.isEmpty && answers.anyRead)
          HomeNote(
            answers.allRead
                ? strings.homeNothingUpcoming(upcomingDays)
                : strings.calendarNothingKnown,
          ),
        if (left > 0) HomeNote(strings.homeMoreNotShown(left)),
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
