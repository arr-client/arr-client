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

String formatWeekday(BuildContext context, DateTime date) =>
    DateFormat.EEEE(Localizations.localeOf(context).toString())
        .format(date.toLocal());

String formatMonthDay(BuildContext context, DateTime date) =>
    DateFormat.MMMd(Localizations.localeOf(context).toString())
        .format(date.toLocal());

String formatYearMonthDay(BuildContext context, DateTime date) =>
    DateFormat.yMMMd(Localizations.localeOf(context).toString())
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
  final offset = _dayNumber(local) - _dayNumber(now.toLocal());
  final relative = showRelativeDates(context);
  final weekday = DateFormat.E(locale).format(local);
  final dayOfMonth = DateFormat.d(locale).format(local);
  final month = DateFormat.MMM(locale).format(local);
  final ahead = offset >= 0 && offset <= 6;
  String withClock(String text) =>
      strings.compactDayTime(text, formatTime(context, local));
  String named(String text) => withTime ? withClock(text) : text;

  if (relative) {
    if (offset == 0) return named(strings.relativeToday);
    if (offset == 1) return named(strings.relativeTomorrow);
    if (offset == -1) return strings.relativeYesterday;
    if (offset >= 2 && offset <= 6) {
      return withTime
          ? withClock(weekday)
          : strings.compactWeekdayDay(weekday, dayOfMonth);
    }
    if (offset >= -6 && offset <= -2) {
      return strings.compactWeekdayDay(weekday, dayOfMonth);
    }
  } else if (offset >= -6 && offset <= 6) {
    final date = strings.compactWeekdayDayMonth(weekday, dayOfMonth, month);
    return ahead && withTime ? withClock(date) : date;
  }
  if (local.year != now.toLocal().year) {
    return strings.compactDayMonthYear(dayOfMonth, month, '${local.year}');
  }
  return strings.compactWeekdayDayMonth(weekday, dayOfMonth, month);
}

int _dayNumber(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;
