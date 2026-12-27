import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'calendar_data.dart';
import 'calendar_page.dart';
import 'calendar_tiles.dart';
import 'merge.dart';
import 'not_in_library_tiles.dart';
import 'today.dart';

class AgendaView extends StatelessWidget {
  const AgendaView({
    required this.today,
    required this.days,
    required this.onMore,
    required this.hidden,
    required this.onHiddenChanged,
    super.key,
  });

  final DateTime today;

  final int days;

  final VoidCallback onMore;

  final Set<String> hidden;
  final ValueChanged<Set<String>> onHiddenChanged;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return CalendarPage<CalendarEvent>(
      provider: agendaEventsProvider(today),
      range: (from: today, to: addDays(today, days)),
      hidden: hidden,
      onHiddenChanged: onHiddenChanged,
      builder: (content) {
        final byDay = releasesByDay(content.answers, options: content.options);
        final tomorrow = addDays(today, 1);
        String heading(DateTime day) {
          final date = formatDay(context, day);
          if (!showRelativeDates(context)) return date;
          if (day == today) return strings.calendarTodayDate(date);
          if (day == tomorrow) return strings.calendarTomorrowDate(date);
          return date;
        }

        final listed = {
          today,
          ...byDay.keys.where((day) => !day.isBefore(today)),
          ...content.unlisted.keys,
        }.toList()..sort();
        return [
          for (final day in listed) ...[
            DayHeading(heading(day)),
            if (byDay[day] case final releases?)
              for (final release in content.listed(releases))
                ReleaseTile(
                  release: release,
                  showService: content.several,
                  swipe: true,
                ),
            if (content.unlisted[day] case final extras?)
              for (final release in extras)
                NotInLibraryTile(
                  release: release,
                  showService: content.several,
                  swipe: true,
                ),
            if (byDay[day] == null && content.unlisted[day] == null)
              CalendarNote(
                content.isComplete
                    ? strings.calendarNothingToday
                    : strings.calendarNothingKnown,
              ),
          ],
          if (content.isComplete && !content.isReading && listed.length == 1)
            CalendarNote(strings.calendarNothingLater(days - 1)),
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Center(
              child: OutlinedButton(
                onPressed: onMore,
                child: Text(strings.calendarShowLater),
              ),
            ),
          ),
        ];
      },
    );
  }
}
