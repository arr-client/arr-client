import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../widgets/app.dart';

Future<BuildContext> _context(
  WidgetTester tester, {
  DisplayPreferences? display,
  bool systemTwentyFour = false,
}) async {
  late BuildContext context;
  final probe = Builder(
    builder: (value) {
      context = value;
      return const SizedBox();
    },
  );
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(alwaysUse24HourFormat: systemTwentyFour),
      child: testApp(
        display == null
            ? probe
            : DisplayFormatsScope(preferences: display, child: probe),
        textScale: null,
      ),
    ),
  );
  return context;
}

void main() {
  final evening = DateTime(2026, 12, 5, 15, 30);

  testWidgets('a calendar day keeps its day and carries the year', (
    tester,
  ) async {
    final context = await _context(tester);
    expect(formatYearMonthDay(context, DateTime(2026, 12, 16)), 'Dec 16, 2026');
    expect(formatYearMonthDay(context, DateTime(2027, 1, 1)), 'Jan 1, 2027');
  });

  testWidgets('a weekday is the full name of the local day', (tester) async {
    final context = await _context(tester);
    expect(formatWeekday(context, DateTime(2026, 11, 24, 9)), 'Tuesday');
    expect(formatWeekday(context, DateTime(2026, 11, 22, 23)), 'Sunday');
    for (final hour in [0, 23]) {
      expect(
        formatWeekday(context, DateTime(2026, 11, 24, hour, 30).toUtc()),
        'Tuesday',
      );
    }
  });

  testWidgets('time follows the device unless a format is chosen', (
    tester,
  ) async {
    expect(formatTime(await _context(tester), evening), '3:30 PM');
    expect(
      formatTime(await _context(tester, systemTwentyFour: true), evening),
      '15:30',
    );
  });

  testWidgets('a chosen 24 hour time wins over a 12 hour device', (
    tester,
  ) async {
    final context = await _context(
      tester,
      display: const DisplayPreferences(timeFormat: TimeFormat.twentyFourHour),
    );

    expect(formatTime(context, evening), '15:30');
  });

  testWidgets('a chosen 12 hour time wins over a 24 hour device', (
    tester,
  ) async {
    final context = await _context(
      tester,
      systemTwentyFour: true,
      display: const DisplayPreferences(timeFormat: TimeFormat.twelveHour),
    );

    expect(formatTime(context, evening), '3:30 PM');
    expect(formatDayAndTime(context, evening), 'Dec 5, 3:30 PM');
  });

  testWidgets('a day and time follows the 24 hour device setting', (
    tester,
  ) async {
    expect(formatDayAndTime(await _context(tester), evening), 'Dec 5, 3:30 PM');
    expect(
      formatDayAndTime(await _context(tester, systemTwentyFour: true), evening),
      'Dec 5, 15:30',
    );
  });

  testWidgets('noon and midnight read 12 PM and 12 AM on a 12 hour device', (
    tester,
  ) async {
    final context = await _context(tester);

    expect(formatTime(context, DateTime(2026, 12, 5, 12)), '12:00 PM');
    expect(formatTime(context, DateTime(2026, 12, 5)), '12:00 AM');
  });

  testWidgets('noon and midnight read 12 PM and 12 AM on a chosen 12 hour '
      'clock', (tester) async {
    final context = await _context(
      tester,
      systemTwentyFour: true,
      display: const DisplayPreferences(timeFormat: TimeFormat.twelveHour),
    );

    expect(formatTime(context, DateTime(2026, 12, 5, 12)), '12:00 PM');
    expect(formatTime(context, DateTime(2026, 12, 5)), '12:00 AM');
    expect(formatDayAndTime(context, DateTime(2026, 12, 5)), 'Dec 5, 12:00 AM');
  });

  testWidgets('noon and midnight read 12:00 and 00:00 on a 24 hour clock', (
    tester,
  ) async {
    final context = await _context(
      tester,
      display: const DisplayPreferences(timeFormat: TimeFormat.twentyFourHour),
    );

    expect(formatTime(context, DateTime(2026, 12, 5, 12)), '12:00');
    expect(formatTime(context, DateTime(2026, 12, 5)), '00:00');
  });

  testWidgets('the first day of the week follows the device by default', (
    tester,
  ) async {
    final context = await _context(tester);

    expect(firstWeekdayIndex(context), 0);
  });

  testWidgets('a chosen first day of the week is used as the index', (
    tester,
  ) async {
    for (final (choice, index) in [
      (FirstWeekday.monday, 1),
      (FirstWeekday.sunday, 0),
      (FirstWeekday.saturday, 6),
    ]) {
      final context = await _context(
        tester,
        display: DisplayPreferences(firstWeekday: choice),
      );

      expect(firstWeekdayIndex(context), index, reason: '$choice');
    }
  });

  testWidgets('relative dates are on unless they are turned off', (
    tester,
  ) async {
    expect(showRelativeDates(await _context(tester)), isTrue);
    expect(
      showRelativeDates(
        await _context(
          tester,
          display: const DisplayPreferences(relativeDates: false),
        ),
      ),
      isFalse,
    );
  });
}
