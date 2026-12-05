import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'calendar_range.dart';
import 'day_stats.dart';
import 'marker_state.dart';

/// The days of a month in whole weeks, starting on the locale's first day, with
/// the days of the months either side that fill the first and last week dimmed.
/// A day with releases shows how many there are in each state.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    required this.month,
    required this.today,
    required this.selected,
    required this.stats,
    required this.onSelected,
    super.key,
  });

  /// Its first day.
  final DateTime month;
  final DateTime today;
  final DateTime selected;

  /// What each local day has.
  final Map<DateTime, DayStats> stats;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final material = MaterialLocalizations.of(context);
    final style = Theme.of(context).textTheme.labelMedium;
    // 0 is Sunday.
    final firstWeekday = material.firstDayOfWeekIndex;
    final range = monthGridRange(month, firstWeekday);
    final weeks = (range.to.difference(range.from).inHours / 24 / 7).round();
    return LayoutBuilder(
      builder: (context, constraints) {
        // A day is a target of 48 dp each way. Where seven of them do not fit
        // the grid scrolls sideways rather than make its days smaller.
        final scrolls = constraints.maxWidth < _minWidth;
        final grid = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: _table(context, firstWeekday, range, weeks, style),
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

  static const _minWidth = 7 * 48.0 + 8;

  Widget _table(
    BuildContext context,
    int firstWeekday,
    ({DateTime from, DateTime to}) range,
    int weeks,
    TextStyle? style,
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
                // Each day's own label says which day it is.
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
              // Cells of a week are as tall as the tallest, which grows
              // with the text.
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
    required this.onSelected,
  });

  final DateTime day;
  final bool inMonth;
  final DateTime today;
  final DateTime selected;
  final Map<DateTime, DayStats> stats;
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
    final counts = dayStats.describe(strings);
    // Today is outlined and the selection filled, so neither relies on a colour
    // alone.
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
                  // Large text shrinks rather than breaks a number in two,
                  // and the markers wrap to more lines rather than clip.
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
                      if (dayStats.total > 0) DayMarkers(stats: dayStats),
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

/// The states of a day's releases, each by its shape, its colour and its count,
/// so that no colour stands alone.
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
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  state.icon,
                  size: scaler.scale(10),
                  color: state.color(theme),
                ),
                Text(
                  material.formatDecimal(stats[state]),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
      ],
    );
  }
}
