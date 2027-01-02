library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/navigation_test.dart' show open, usePhone;
import '../../app/support.dart';

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    100,
    scrollable: find.byType(Scrollable).last,
    maxScrolls: 100,
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _reveal(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<TestApp> _settings(WidgetTester tester) async {
  usePhone(tester);
  final app = await TestApp.start(tester);
  await app.pump(tester);
  await open(tester, 'More');
  await _tap(tester, find.text('Settings'));
  return app;
}

void main() {
  testWidgets('relative dates are on by default and the choice is kept', (
    tester,
  ) async {
    final app = await _settings(tester);
    final tile = find.widgetWithText(SwitchListTile, 'Relative dates');
    await _reveal(tester, tile);
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    expect(
      (await app.services.preferences.read()).display.relativeDates,
      isTrue,
    );

    await _tap(tester, tile);

    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(
      (await app.services.preferences.read()).display.relativeDates,
      isFalse,
    );
    await app.stop(tester);
  });

  testWidgets('the time format and the first day of the week are kept', (
    tester,
  ) async {
    final app = await _settings(tester);
    expect(
      (await app.services.preferences.read()).display,
      const DisplayPreferences(),
    );

    await _tap(tester, find.text('24 hour'));
    await _tap(tester, find.text('Saturday'));

    final display = (await app.services.preferences.read()).display;
    expect(display.timeFormat, TimeFormat.twentyFourHour);
    expect(display.firstWeekday, FirstWeekday.saturday);

    await _tap(tester, find.text('12 hour'));
    await _tap(tester, find.text('Monday'));

    final changed = (await app.services.preferences.read()).display;
    expect(changed.timeFormat, TimeFormat.twelveHour);
    expect(changed.firstWeekday, FirstWeekday.monday);
    await app.stop(tester);
  });

  testWidgets('the chosen time format reaches every screen at once', (
    tester,
  ) async {
    final app = await _settings(tester);
    final instant = DateTime(2026, 12, 5, 15, 30);
    String shown() =>
        formatTime(tester.element(find.byType(Scaffold).last), instant);

    await _tap(tester, find.text('24 hour'));
    expect(shown(), '15:30');

    await _tap(tester, find.text('12 hour'));
    expect(shown(), '3:30 PM');
    await app.stop(tester);
  });

  for (final (width, scale) in [(320.0, 2.0), (411.0, 1.0)]) {
    for (final black in [false, true]) {
      testWidgets('the display choices are reachable at $width dp, text x$scale'
          '${black ? ', true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        useScreenSize(tester, width, 640);
        useTextScale(tester, scale);
        final app = await TestApp.start(tester);
        if (black) {
          await app.services.preferences.setThemeMode(AppThemeMode.dark);
          await app.services.preferences.setTrueBlack(true);
        }
        await app.pump(tester);
        await open(tester, 'More');
        await _tap(tester, find.text('Settings'));

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !black, pages: 60);
        semantics.dispose();
        await app.stop(tester);
      });
    }
  }
}
