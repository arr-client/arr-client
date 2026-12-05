import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'calendar_data.dart';
import 'calendar_page.dart';
import 'calendar_range.dart';
import 'calendar_summary.dart';
import 'calendar_tiles.dart';
import 'day_stats.dart';
import 'merge.dart';
import 'today.dart';
import 'week_grid.dart';

/// A week as a guide: what comes out on each day, for each show.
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

  /// A day of the week shown.
  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  final Set<String> hidden;
  final ValueChanged<Set<String>> onHiddenChanged;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final material = MaterialLocalizations.of(context);
    final firstWeekday = material.firstDayOfWeekIndex;
    final range = weekRange(selected, firstWeekday);
    final last = addDays(range.to, -1);

    // To today where the week has it, otherwise to the week's first day.
    void show(DateTime day) {
      final week = weekRange(day, firstWeekday);
      onSelected(
        !today.isBefore(week.from) && today.isBefore(week.to)
            ? today
            : week.from,
      );
    }

    final header = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            tooltip: strings.calendarPreviousWeek,
            onPressed: () => show(addDays(range.from, -7)),
          ),
          Expanded(
            child: Semantics(
              header: true,
              liveRegion: true,
              child: Text(
                strings.calendarWeekRange(
                  material.formatMediumDate(range.from),
                  material.formatMediumDate(last),
                ),
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.today_outlined),
            tooltip: strings.calendarGoToToday,
            onPressed: () => onSelected(today),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            tooltip: strings.calendarNextWeek,
            onPressed: () => show(range.to),
          ),
        ],
      ),
    );

    return CalendarPage<CalendarEvent>(
      provider: calendarEventsProvider(range),
      hidden: hidden,
      onHiddenChanged: onHiddenChanged,
      leading: [header],
      builder: (content) {
        final byDay = releasesByDay(content.answers);
        final rows = guideRows(byDay, range.from);
        return [
          CalendarSummary(
            total: statsOfRange(statsByDay(byDay), range.from, range.to),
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
            ),
        ];
      },
    );
  }
}
