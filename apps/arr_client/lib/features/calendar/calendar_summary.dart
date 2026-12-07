import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'day_stats.dart';
import 'marker_state.dart';

class CalendarSummary extends StatelessWidget {
  const CalendarSummary({required this.total, this.days, super.key});

  final DayStats total;

  final List<DayStats>? days;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    final days = this.days;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: margin, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            label: strings.calendarSummaryLabel(total.describe(strings)),
            child: ExcludeSemantics(
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    strings.calendarReleaseCount(total.total),
                    style: theme.textTheme.labelLarge,
                  ),
                  if (total.total > 0)
                    for (final state in MarkerState.values)
                      if (total[state] > 0)
                        _Legend(
                          icon: state.icon,
                          color: state.color(context),
                          text: state.label(strings, total[state]),
                          style: theme.textTheme.labelLarge,
                        ),
                ],
              ),
            ),
          ),
          if (days != null && total.total > 0) ...[
            const SizedBox(height: 8),
            _Chart(days: days),
          ],
        ],
      ),
    );
  }
}

class _Chart extends StatelessWidget {
  const _Chart({required this.days});

  final List<DayStats> days;

  static const _height = 56.0;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final most = days.fold(0, (most, day) => math.max(most, day.total));
    final fill = MarkerState.downloaded.color(context);
    final outline = theme.colorScheme.onSurfaceVariant;
    return Semantics(
      container: true,
      label: strings.calendarChartLabel(most),
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings.calendarChartTitle,
              style: theme.textTheme.labelMedium,
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: _height,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final day in days)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (day.total > day.downloaded)
                              Container(
                                height:
                                    _height *
                                    (day.total - day.downloaded) /
                                    most,
                                decoration: BoxDecoration(
                                  border: Border.all(color: outline),
                                ),
                              ),
                            if (day.downloaded > 0)
                              Container(
                                height: _height * day.downloaded / most,
                                color: fill,
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 12,
              runSpacing: 2,
              children: [
                _Legend(
                  icon: Icons.square,
                  color: fill,
                  text: MarkerState.downloaded.label(
                    strings,
                    days.fold(0, (sum, day) => sum + day.downloaded),
                  ),
                  style: theme.textTheme.labelSmall,
                ),
                _Legend(
                  icon: Icons.check_box_outline_blank,
                  color: outline,
                  text: strings.calendarStatNotDownloaded(
                    days.fold(
                      0,
                      (sum, day) => sum + day.total - day.downloaded,
                    ),
                  ),
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({
    required this.icon,
    required this.color,
    required this.text,
    required this.style,
  });

  final IconData icon;
  final Color color;
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Icon(
            icon,
            size: MediaQuery.textScalerOf(context).scale(14),
            color: color,
          ),
        ),
        TextSpan(text: ' $text'),
      ],
    ),
    style: style,
  );
}
