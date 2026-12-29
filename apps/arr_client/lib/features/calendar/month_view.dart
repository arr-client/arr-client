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
import 'month_grid.dart';
import 'month_posters.dart';
import 'not_in_library_tiles.dart';
import 'today.dart';

class MonthView extends StatelessWidget {
  const MonthView({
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
    final material = MaterialLocalizations.of(context);
    final first = DateTime(selected.year, selected.month);
    final next = DateTime(selected.year, selected.month + 1);
    final range = monthGridRange(first, firstWeekdayIndex(context));

    void show(DateTime month) => onSelected(
      month.year == today.year && month.month == today.month ? today : month,
    );

    final header = CalendarNav(
      heading: material.formatMonthYear(first),
      previousTooltip: material.previousMonthTooltip,
      nextTooltip: material.nextMonthTooltip,
      onPrevious: () => show(DateTime(selected.year, selected.month - 1)),
      onToday: () => onSelected(today),
      onNext: () => show(next),
    );

    return CalendarPage<CalendarEvent>(
      provider: calendarEventsProvider(range),
      range: range,
      hidden: hidden,
      onHiddenChanged: onHiddenChanged,
      leading: [header],
      builder: (content) {
        final byDay = releasesByDay(content.answers, options: content.options);
        final stats = statsByDay(byDay, now: content.now);
        final listed = {
          for (final MapEntry(:key, :value) in byDay.entries)
            key: content.listed(value),
        };
        final grid = MonthGrid(
          month: first,
          today: today,
          selected: selected,
          stats: stats,
          now: content.now,
          posters: listed,
          unlisted: {
            for (final MapEntry(:key, :value) in content.unlisted.entries)
              key: value.length,
          },
          onSelected: onSelected,
        );
        final summary = CalendarSummary(
          total: statsOfRange(stats, first, next),
          days: [
            for (var d = first; d.isBefore(next); d = addDays(d, 1))
              stats[d] ?? DayStats.empty,
          ],
        );
        return [
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 600;
              final gridWidth = stacked
                  ? constraints.maxWidth
                  : constraints.maxWidth / 2;
              final strip =
                  !monthCellsShowPosters(monthCellWidth(gridWidth)) &&
                      (listed[selected]?.isNotEmpty ?? false)
                  ? DayPosterStrip(
                      releases: listed[selected]!,
                      now: content.now,
                      margin: stacked
                          ? pageMargin(context)
                          : screenMargin(gridWidth),
                    )
                  : null;
              final day = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DayHeading(formatDay(context, selected)),
                  ?strip,
                  if (listed[selected] case final releases?)
                    for (final release in releases)
                      ReleaseTile(
                        release: release,
                        showService: content.several,
                      ),
                  if (content.unlisted[selected] case final extras?)
                    for (final release in extras)
                      NotInLibraryTile(
                        release: release,
                        showService: content.several,
                      ),
                  if (byDay[selected] == null &&
                      content.unlisted[selected] == null)
                    CalendarNote(
                      content.isComplete
                          ? strings.calendarNothingOnDay
                          : strings.calendarNothingKnown,
                    ),
                ],
              );
              return stacked
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [summary, grid, day],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: Column(children: [summary, grid])),
                        Expanded(child: day),
                      ],
                    );
            },
          ),
        ];
      },
    );
  }
}
