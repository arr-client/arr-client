library;

import 'package:core/core.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';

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
    '${formatMonthDay(context, instant)}, ${formatTime(context, instant)}';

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

String formatSpokenWhen(
  BuildContext context,
  DateTime instant, {
  bool withTime = true,
}) {
  final day = formatDay(context, instant);
  return withTime
      ? UiLocalizations.of(context)
            .spokenDayTime(day, formatTime(context, instant))
      : day;
}

String formatCompactWhen(
  BuildContext context,
  DateTime instant, {
  required DateTime now,
  bool withTime = true,
}) {
  final strings = UiLocalizations.of(context);
  final locale = Localizations.localeOf(context).toString();
  final local = instant.toLocal();
  final today = _dayNumber(now.toLocal());
  final day = _dayNumber(local);
  final offset = day - today;
  final relative = showRelativeDates(context);
  final time = formatTime(context, local);
  String withClock(String text) => strings.compactDayTime(text, time);
  final weekday = DateFormat.E(locale).format(local);
  final dayOfMonth = DateFormat.d(locale).format(local);
  final month = DateFormat.MMM(locale).format(local);
  final soon = withTime && offset >= 0 && offset <= 6;

  if (local.year != now.toLocal().year) {
    return strings.compactDayMonthYear(dayOfMonth, month, '${local.year}');
  }
  if (relative) {
    if (offset == 0) {
      return withTime
          ? withClock(strings.relativeToday)
          : strings.relativeToday;
    }
    if (offset == 1) {
      return soon
          ? withClock(strings.relativeTomorrow)
          : strings.relativeTomorrow;
    }
    if (offset == -1) return strings.relativeYesterday;
    final first = firstWeekdayIndex(context);
    final todayIndex = now.toLocal().weekday % 7;
    final weekStart = today - (todayIndex - first + 7) % 7;
    if (day >= weekStart && day < weekStart + 7) {
      if (soon) return withClock(weekday);
      return strings.compactWeekdayDay(weekday, dayOfMonth);
    }
  }
  final date = strings.compactWeekdayDayMonth(weekday, dayOfMonth, month);
  return soon && !relative ? withClock(date) : date;
}

int _dayNumber(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;
