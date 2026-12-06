import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../widgets/app.dart';

Future<BuildContext> _context(
  WidgetTester tester, {
  DisplayPreferences display = const DisplayPreferences(
    timeFormat: TimeFormat.twentyFourHour,
    firstWeekday: FirstWeekday.monday,
  ),
}) async {
  late BuildContext context;
  await tester.pumpWidget(
    testApp(
      DisplayFormatsScope(
        preferences: display,
        child: Builder(
          builder: (value) {
            context = value;
            return const SizedBox();
          },
        ),
      ),
      textScale: null,
    ),
  );
  return context;
}

void main() {
  final now = DateTime(2026, 12, 6, 10);

  String when(BuildContext context, DateTime instant, {bool withTime = true}) =>
      formatCompactWhen(context, instant, now: now, withTime: withTime);

  testWidgets('today and tomorrow are words with the time', (tester) async {
    final context = await _context(tester);

    expect(when(context, DateTime(2026, 12, 6, 12)), 'Today 12:00');
    expect(when(context, DateTime(2026, 12, 6, 8)), 'Today 08:00');
    expect(when(context, DateTime(2026, 12, 7, 12)), 'Tomorrow 12:00');
  });

  testWidgets('yesterday is a word and never carries the time', (tester) async {
    final context = await _context(tester);

    expect(when(context, DateTime(2026, 12, 5, 21)), 'Yesterday');
  });

  testWidgets('a date without a known time has no time', (tester) async {
    final context = await _context(tester);

    expect(when(context, DateTime(2026, 12, 6), withTime: false), 'Today');
    expect(when(context, DateTime(2026, 12, 7), withTime: false), 'Tomorrow');
    expect(when(context, DateTime(2026, 12, 8), withTime: false), 'Tue 8 Dec');
  });

  testWidgets('a day later this week is the weekday and the time', (
    tester,
  ) async {
    final context = await _context(
      tester,
      display: const DisplayPreferences(
        timeFormat: TimeFormat.twentyFourHour,
        firstWeekday: FirstWeekday.sunday,
      ),
    );

    expect(when(context, DateTime(2026, 12, 8, 12)), 'Tue 12:00');
    expect(when(context, DateTime(2026, 12, 12, 20, 30)), 'Sat 20:30');
    expect(when(context, DateTime(2026, 12, 8), withTime: false), 'Tue 8');
  });

  testWidgets('the first weekday decides which days are this week', (
    tester,
  ) async {
    final monday = await _context(tester);
    expect(when(monday, DateTime(2026, 12, 8, 12)), 'Tue 8 Dec');
    expect(when(monday, DateTime(2026, 12, 4, 12)), 'Fri 4');

    final saturday = await _context(
      tester,
      display: const DisplayPreferences(
        timeFormat: TimeFormat.twentyFourHour,
        firstWeekday: FirstWeekday.saturday,
      ),
    );
    expect(when(saturday, DateTime(2026, 12, 8, 12)), 'Tue 12:00');
    expect(when(saturday, DateTime(2026, 12, 12, 12)), 'Sat 12 Dec');
    expect(when(saturday, DateTime(2026, 12, 4, 12)), 'Fri 4 Dec');
  });

  testWidgets('a past day this week is the weekday and the day number', (
    tester,
  ) async {
    final context = await _context(tester);

    expect(when(context, DateTime(2026, 12, 4, 21)), 'Fri 4');
    expect(when(context, DateTime(2026, 12, 1, 21)), 'Tue 1');
  });

  testWidgets('other days of the year are the weekday, day and month', (
    tester,
  ) async {
    final context = await _context(tester);

    expect(when(context, DateTime(2026, 11, 24, 21)), 'Tue 24 Nov');
    expect(when(context, DateTime(2026, 12, 15, 12)), 'Tue 15 Dec');
    expect(when(context, DateTime(2026, 12, 29, 12)), 'Tue 29 Dec');
  });

  testWidgets('another year carries the year and no weekday', (tester) async {
    final context = await _context(tester);

    expect(when(context, DateTime(2027, 1, 5, 12)), '5 Jan 2027');
    expect(when(context, DateTime(2025, 12, 25, 12)), '25 Dec 2025');
  });

  testWidgets('the time follows the 12 and 24 hour choice', (tester) async {
    final twelve = await _context(
      tester,
      display: const DisplayPreferences(
        timeFormat: TimeFormat.twelveHour,
        firstWeekday: FirstWeekday.sunday,
      ),
    );

    expect(when(twelve, DateTime(2026, 12, 6, 12)), 'Today 12:00 PM');
    expect(when(twelve, DateTime(2026, 12, 7, 0, 5)), 'Tomorrow 12:05 AM');
    expect(when(twelve, DateTime(2026, 12, 8, 15, 30)), 'Tue 3:30 PM');
  });

  testWidgets('without relative dates every day is weekday, day and month', (
    tester,
  ) async {
    final context = await _context(
      tester,
      display: const DisplayPreferences(
        relativeDates: false,
        timeFormat: TimeFormat.twentyFourHour,
        firstWeekday: FirstWeekday.monday,
      ),
    );

    expect(when(context, DateTime(2026, 12, 6, 12)), 'Sun 6 Dec 12:00');
    expect(when(context, DateTime(2026, 12, 7, 12)), 'Mon 7 Dec 12:00');
    expect(when(context, DateTime(2026, 12, 12, 12)), 'Sat 12 Dec 12:00');
    expect(when(context, DateTime(2026, 12, 13, 12)), 'Sun 13 Dec');
    expect(when(context, DateTime(2026, 12, 5, 21)), 'Sat 5 Dec');
    expect(when(context, DateTime(2026, 12, 8), withTime: false), 'Tue 8 Dec');
    expect(when(context, DateTime(2027, 1, 5, 12)), '5 Jan 2027');
  });

  testWidgets('the spoken form is the full date and the time', (tester) async {
    final context = await _context(tester);

    expect(
      formatSpokenWhen(context, DateTime(2026, 12, 8, 12)),
      'Tuesday, December 8, 2026, 12:00',
    );
    expect(
      formatSpokenWhen(context, DateTime(2026, 12, 8), withTime: false),
      'Tuesday, December 8, 2026',
    );
  });

  testWidgets('a UTC instant is shown in local time', (tester) async {
    final context = await _context(tester);
    final instant = DateTime.utc(2026, 12, 7, 12);

    expect(when(context, instant), when(context, instant.toLocal()));
  });
}
