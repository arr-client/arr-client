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
