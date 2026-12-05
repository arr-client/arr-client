/// Which days a month or a week shows. Days are local midnights, and are
/// counted as dates, not as 24 hours, so that a change of the clocks does not
/// shift them.
library;

import 'today.dart';

/// The days a month grid shows: whole weeks from the first day of the week
/// that holds the first of [month] up to, but not including, the day after the
/// week that holds its last. [firstWeekday] is as in
/// `MaterialLocalizations.firstDayOfWeekIndex`: 0 is Sunday.
({DateTime from, DateTime to}) monthGridRange(
  DateTime month,
  int firstWeekday,
) {
  final first = DateTime(month.year, month.month);
  final last = DateTime(month.year, month.month + 1, 0);
  final lead = (first.weekday % 7 - firstWeekday + 7) % 7;
  final trail = 6 - (last.weekday % 7 - firstWeekday + 7) % 7;
  return (
    from: DateTime(first.year, first.month, first.day - lead),
    to: DateTime(last.year, last.month, last.day + trail + 1),
  );
}

/// The week that holds [day], from its first day up to the next week's.
({DateTime from, DateTime to}) weekRange(DateTime day, int firstWeekday) {
  final lead = (day.weekday % 7 - firstWeekday + 7) % 7;
  final from = DateTime(day.year, day.month, day.day - lead);
  return (from: from, to: addDays(from, 7));
}
