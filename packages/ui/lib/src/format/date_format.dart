library;

import 'package:material_ui/material_ui.dart';

String formatDay(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(context).formatFullDate(date.toLocal());

String formatTime(BuildContext context, DateTime instant) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(instant.toLocal()),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

String formatCalendarDay(BuildContext context, DateTime day) =>
    MaterialLocalizations.of(context)
        .formatFullDate(DateTime(day.year, day.month, day.day));
