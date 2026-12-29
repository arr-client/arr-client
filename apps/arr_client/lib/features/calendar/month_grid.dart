import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'calendar_range.dart';
import 'day_stats.dart';
import 'marker_state.dart';
import 'merge.dart';
import 'month_posters.dart';

class MonthGrid extends StatelessWidget {
  const MonthGrid({
    required this.month,
    required this.today,
    required this.selected,
    required this.stats,
    required this.onSelected,
    this.unlisted = const {},
    required this.now,
    this.posters = const {},
    super.key,
  });

  final DateTime month;
  final DateTime today;
  final DateTime selected;

  final Map<DateTime, DayStats> stats;
  final Map<DateTime, List<DatedRelease>> posters;
  final DateTime now;
  final Map<DateTime, int> unlisted;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium;
    final firstWeekday = firstWeekdayIndex(context);
    final range = monthGridRange(month, firstWeekday);
    final weeks = (range.to.difference(range.from).inHours / 24 / 7).round();
    return LayoutBuilder(
      builder: (context, constraints) {
        final scrolls = constraints.maxWidth < _minWidth;
        final cellWidth = monthCellWidth(constraints.maxWidth);
        final grid = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: _table(context, firstWeekday, range, weeks, style, cellWidth),
        );
        return scrolls
            ? SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(width: _minWidth, child: grid),
              )
            : grid;
      },
    );
  }

  static const _minWidth = monthGridMinWidth;

  Widget _table(
    BuildContext context,
    int firstWeekday,
    ({DateTime from, DateTime to}) range,
    int weeks,
    TextStyle? style,
    double cellWidth,
  ) {
    final material = MaterialLocalizations.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Table(
        children: [
          TableRow(
            children: [
              for (var i = 0; i < 7; i++)
                ExcludeSemantics(
                  child: Text(
                    material.narrowWeekdays[(firstWeekday + i) % 7],
                    style: style,
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
          for (var week = 0; week < weeks; week++)
            TableRow(
              children: [
                for (var i = 0; i < 7; i++)
                  _Day(
                    day: DateTime(
                      range.from.year,
                      range.from.month,
                      range.from.day + week * 7 + i,
                    ),
                    inMonth:
                        DateTime(
                          range.from.year,
                          range.from.month,
                          range.from.day + week * 7 + i,
                        ).month ==
                        month.month,
                    today: today,
                    selected: selected,
                    stats: stats,
                    unlisted: unlisted,
                    posters: posters,
                    now: now,
                    cellWidth: cellWidth,
                    onSelected: onSelected,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.inMonth,
    required this.today,
    required this.selected,
    required this.stats,
    required this.unlisted,
    required this.posters,
    required this.now,
    required this.cellWidth,
    required this.onSelected,
  });

  final DateTime day;
  final bool inMonth;
  final DateTime today;
  final DateTime selected;
  final Map<DateTime, DayStats> stats;
  final Map<DateTime, int> unlisted;
  final Map<DateTime, List<DatedRelease>> posters;
  final DateTime now;
  final double cellWidth;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final material = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dayStats = stats[day] ?? DayStats.empty;
    final isToday = day == today;
    final isSelected = day == selected;
    final extras = unlisted[day] ?? 0;
    final posterDay = monthCellsShowPosters(cellWidth) ? posters[day] : null;
    final counts = [
      if (dayStats.total > 0 || extras == 0) dayStats.describe(strings),
      if (extras > 0) strings.calendarNotInLibraryCount(extras),
    ].join(', ');
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: isToday
          ? BorderSide(color: colors.primary, width: 2)
          : BorderSide.none,
    );
    final number = isSelected || inMonth
        ? colors.onSurface
        : colors.onSurfaceVariant;
    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: [
        formatDay(context, day),
        if (isToday) strings.calendarToday,
        counts,
      ].join(', '),
      onTap: () => onSelected(day),
      excludeSemantics: true,
      child: Tooltip(
        message: counts,
        excludeFromSemantics: true,
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: Material(
            color: isSelected
                ? colors.surfaceContainerHighest
                : colors.surface.withValues(alpha: 0),
            shape: shape,
            child: InkWell(
              customBorder: shape,
              onTap: () => onSelected(day),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          material.formatDecimal(day.day),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: number,
                            fontWeight: isToday ? FontWeight.bold : null,
                          ),
                        ),
                      ),
                      if (posterDay case final releases?
                          when releases.isNotEmpty)
                        CellPosters(
                          releases: releases,
                          now: now,
                          cellWidth: cellWidth,
                        ),
                      if (dayStats.total > 0) DayMarkers(stats: dayStats),
                      if (extras > 0) UnlistedMarker(count: extras),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class UnlistedMarker extends StatelessWidget {
  const UnlistedMarker({required this.count, super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.add_circle_outline,
            size: scaler.scale(10),
            color: theme.colorScheme.onSurface,
          ),
          Text(
            MaterialLocalizations.of(context).formatDecimal(count),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class DayMarkers extends StatelessWidget {
  const DayMarkers({required this.stats, super.key});

  final DayStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final material = MaterialLocalizations.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 3,
      children: [
        for (final state in MarkerState.values)
          if (stats[state] > 0)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    state.icon,
                    size: scaler.scale(10),
                    color: state.color(context),
                  ),
                  Text(
                    material.formatDecimal(stats[state]),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}
