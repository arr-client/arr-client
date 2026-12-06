library;

import 'package:core/core.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

class DisplayFormatsScope extends InheritedWidget {
  const DisplayFormatsScope({
    required this.preferences,
    required super.child,
    super.key,
  });

  final DisplayPreferences preferences;

  static DisplayPreferences of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<DisplayFormatsScope>()
          ?.preferences ??
      const DisplayPreferences();

  @override
  bool updateShouldNotify(DisplayFormatsScope oldWidget) =>
      oldWidget.preferences != preferences;
}

String formatDay(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(context).formatFullDate(date.toLocal());

String formatShortDay(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(context).formatShortDate(date.toLocal());

String formatMediumDay(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(context).formatMediumDate(date.toLocal());

String formatMonthDay(BuildContext context, DateTime date) =>
    DateFormat.MMMd(Localizations.localeOf(context).toString())
        .format(date.toLocal());

String formatNumericMonthDay(BuildContext context, DateTime date) =>
    DateFormat.Md(Localizations.localeOf(context).toString())
        .format(date.toLocal());

String formatDayAndTime(BuildContext context, DateTime instant) =>
    DisplayFormatsScope.of(context).timeFormat == TimeFormat.system
    ? DateFormat.MMMd(Localizations.localeOf(context).toString())
          .add_jm()
          .format(instant.toLocal())
    : '${formatMonthDay(context, instant)}, ${formatTime(context, instant)}';

String formatTime(BuildContext context, DateTime instant) {
  final local = instant.toLocal();
  final material = MaterialLocalizations.of(context);
  return switch (DisplayFormatsScope.of(context).timeFormat) {
    TimeFormat.system => material.formatTimeOfDay(
      TimeOfDay.fromDateTime(local),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    ),
    TimeFormat.twentyFourHour => material.formatTimeOfDay(
      TimeOfDay.fromDateTime(local),
      alwaysUse24HourFormat: true,
    ),
    TimeFormat.twelveHour => DateFormat(
      'h:mm a',
      Localizations.localeOf(context).toString(),
    ).format(local),
  };
}

String formatCalendarDay(BuildContext context, DateTime day) =>
    MaterialLocalizations.of(context)
        .formatFullDate(DateTime(day.year, day.month, day.day));

int firstWeekdayIndex(BuildContext context) =>
    DisplayFormatsScope.of(context).firstWeekday.materialIndex ??
    MaterialLocalizations.of(context).firstDayOfWeekIndex;

bool showRelativeDates(BuildContext context) =>
    DisplayFormatsScope.of(context).relativeDates;
