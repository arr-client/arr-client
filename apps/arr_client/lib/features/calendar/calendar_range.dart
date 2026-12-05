library;

import 'today.dart';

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

({DateTime from, DateTime to}) weekRange(DateTime day, int firstWeekday) {
  final lead = (day.weekday % 7 - firstWeekday + 7) % 7;
  final from = DateTime(day.year, day.month, day.day - lead);
  return (from: from, to: addDays(from, 7));
}
