import 'package:core/core.dart' show ItemState;
import 'package:material_ui/material_ui.dart';

import '../format/date_format.dart';
import '../l10n/generated/ui_localizations.dart';
import '../theme/item_state_colors.dart';
import 'screen_margin.dart';

class DayClockScope extends InheritedWidget {
  const DayClockScope({required this.now, required super.child, super.key});

  final DateTime Function() now;

  static DateTime of(BuildContext context) =>
      (context.getInheritedWidgetOfExactType<DayClockScope>()?.now ??
      DateTime.now)();

  @override
  bool updateShouldNotify(DayClockScope oldWidget) => false;
}

String dayHeadingText(
  BuildContext context,
  DateTime? day, {
  bool relative = true,
}) {
  final strings = UiLocalizations.of(context);
  if (day == null) return strings.dayUnknown;
  final date = formatCalendarDay(context, day);
  if (!relative || !showRelativeDates(context)) return date;
  final now = DayClockScope.of(context).toLocal();
  final today = DateTime(now.year, now.month, now.day);
  if (day == today) return strings.dayToday(date);
  if (day == DateTime(today.year, today.month, today.day - 1)) {
    return strings.dayYesterday(date);
  }
  return date;
}

class DayHeading extends StatelessWidget {
  const DayHeading(
    this.text, {
    this.count,
    this.partial = false,
    this.flagged,
    this.flaggedIcon = Icons.error_outline,
    super.key,
  });

  final String text;

  final int? count;

  final bool partial;

  final String? flagged;

  final IconData flaggedIcon;

  @override
  Widget build(BuildContext context) {
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    final theme = Theme.of(context);
    final strings = UiLocalizations.of(context);
    final counted = switch (count) {
      final count? =>
        partial ? strings.dayEventsLoaded(count) : strings.dayEvents(count),
      null => null,
    };
    final tone = ItemStateColors.ofContext(context).of(ItemState.missing);
    final scaled = MediaQuery.textScalerOf(context).scale(16);
    return Padding(
      padding: EdgeInsets.fromLTRB(margin, 16, margin, 4),
      child: Semantics(
        header: true,
        excludeSemantics: true,
        label: [text, ?counted, ?flagged].join('. '),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text, style: theme.textTheme.titleSmall),
            if (counted != null || flagged != null)
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (counted != null)
                    Text(counted, style: theme.textTheme.bodySmall),
                  if (flagged != null)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: tone.container,
                        border: Border.all(color: tone.accent),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(flaggedIcon, size: scaled, color: tone.accent),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                flagged!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: tone.onContainer,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
