import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'calendar_data.dart';
import 'calendar_page.dart';
import 'calendar_range.dart';
import 'calendar_summary.dart';
import 'calendar_tiles.dart';
import 'day_stats.dart';
import 'merge.dart';
import 'month_grid.dart';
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

    final header = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            tooltip: material.previousMonthTooltip,
            onPressed: () => show(DateTime(selected.year, selected.month - 1)),
          ),
          Expanded(
            child: Semantics(
              header: true,
              liveRegion: true,
              child: Text(
                material.formatMonthYear(first),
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
            tooltip: material.nextMonthTooltip,
            onPressed: () => show(next),
          ),
        ],
      ),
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
        final grid = MonthGrid(
          month: first,
          today: today,
          selected: selected,
          stats: stats,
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
        final day = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DayHeading(formatDay(context, selected)),
            if (byDay[selected] case final releases?)
              for (final release in content.listed(releases))
                ReleaseTile(release: release, showService: content.several),
            if (content.unlisted[selected] case final extras?)
              for (final release in extras)
                NotInLibraryTile(
                  release: release,
                  showService: content.several,
                ),
            if (byDay[selected] == null && content.unlisted[selected] == null)
              CalendarNote(
                content.isComplete
                    ? strings.calendarNothingOnDay
                    : strings.calendarNothingKnown,
              ),
          ],
        );
        return [
          LayoutBuilder(
            builder: (context, constraints) => constraints.maxWidth < 600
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
                  ),
          ),
        ];
      },
    );
  }
}
