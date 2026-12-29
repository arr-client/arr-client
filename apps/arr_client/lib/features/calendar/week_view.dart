import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'calendar_data.dart';
import 'calendar_nav.dart';
import 'calendar_page.dart';
import 'calendar_range.dart';
import 'calendar_summary.dart';
import 'calendar_tiles.dart';
import 'day_stats.dart';
import 'merge.dart';
import 'today.dart';
import 'week_grid.dart';

class WeekView extends StatelessWidget {
  const WeekView({
    required this.today,
    required this.selected,
    required this.onSelected,
    required this.hidden,
    required this.onHiddenChanged,
    super.key,
  });

  final DateTime today;

  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  final Set<String> hidden;
  final ValueChanged<Set<String>> onHiddenChanged;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final firstWeekday = firstWeekdayIndex(context);
    final range = weekRange(selected, firstWeekday);
    final last = addDays(range.to, -1);

    void show(DateTime day) {
      final week = weekRange(day, firstWeekday);
      onSelected(
        !today.isBefore(week.from) && today.isBefore(week.to)
            ? today
            : week.from,
      );
    }

    final header = CalendarNav(
      heading: strings.calendarWeekRange(
        formatMediumDay(context, range.from),
        formatMediumDay(context, last),
      ),
      previousTooltip: strings.calendarPreviousWeek,
      nextTooltip: strings.calendarNextWeek,
      onPrevious: () => show(addDays(range.from, -7)),
      onToday: () => onSelected(today),
      onNext: () => show(range.to),
    );

    return CalendarPage<CalendarEvent>(
      provider: calendarEventsProvider(range),
      range: range,
      hidden: hidden,
      onHiddenChanged: onHiddenChanged,
      leading: [header],
      builder: (content) {
        final byDay = releasesByDay(content.answers, options: content.options);
        final rows = guideRows(byDay, range.from, unlisted: content.unlisted);
        return [
          CalendarSummary(
            total: statsOfRange(
              statsByDay(byDay, now: content.now),
              range.from,
              range.to,
            ),
          ),
          if (rows.isEmpty)
            CalendarNote(
              content.isComplete
                  ? strings.calendarGuideNothing
                  : strings.calendarNothingKnown,
            )
          else
            WeekGrid(
              from: range.from,
              today: today,
              rows: rows,
              showService: content.several,
              collapse: content.options.collapse,
            ),
        ];
      },
    );
  }
}
