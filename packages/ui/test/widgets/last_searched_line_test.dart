import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import 'app.dart';

final _now = DateTime.utc(2026, 12, 18, 12);

Widget _line({
  DateTime? searched,
  bool reported = true,
  Staleness? staleness,
  DisplayPreferences display = const DisplayPreferences(),
}) => DisplayFormatsScope(
  preferences: display,
  child: LastSearchedLine(
    searched: searched,
    reported: reported,
    staleness: staleness,
    now: _now,
  ),
);

void main() {
  testWidgets('says never searched in words with an icon when reported', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(testApp(_line()));

    expect(find.text('Never searched'), findsOneWidget);
    expect(find.byIcon(Icons.search_off), findsOneWidget);
    expect(find.bySemanticsLabel('Never searched'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('shows nothing for an absent field the server never sends', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(_line(reported: false)));

    expect(find.byType(Text), findsNothing);
    expect(find.byType(Icon), findsNothing);
  });

  testWidgets('shows a time the server did send even when not reported', (
    tester,
  ) async {
    await tester.pumpWidget(
      testApp(
        _line(
          searched: _now.subtract(const Duration(days: 3)),
          reported: false,
        ),
      ),
    );

    expect(find.text('Last searched 3 days ago'), findsOneWidget);
  });

  for (final (ago, text) in [
    (const Duration(seconds: 20), 'Last searched less than a minute ago'),
    (const Duration(minutes: 1), 'Last searched 1 minute ago'),
    (const Duration(minutes: 59), 'Last searched 59 minutes ago'),
    (const Duration(hours: 1), 'Last searched 1 hour ago'),
    (const Duration(hours: 23), 'Last searched 23 hours ago'),
    (const Duration(days: 1), 'Last searched 1 day ago'),
    (const Duration(days: 3), 'Last searched 3 days ago'),
  ]) {
    testWidgets('says ${ago.inSeconds} seconds ago in words', (tester) async {
      await tester.pumpWidget(testApp(_line(searched: _now.subtract(ago))));

      expect(find.text(text), findsOneWidget);
      expect(find.byIcon(Icons.search), findsOneWidget);
    });
  }

  testWidgets('says the date and time when relative dates are off', (
    tester,
  ) async {
    await tester.pumpWidget(
      testApp(
        _line(
          searched: DateTime(2026, 3, 1, 15, 30),
          display: const DisplayPreferences(
            relativeDates: false,
            timeFormat: TimeFormat.twentyFourHour,
          ),
        ),
      ),
    );

    expect(
      find.text('Last searched Sunday, March 1, 2026, 15:30'),
      findsOneWidget,
    );
  });

  testWidgets('the exact time is on tap and in the spoken label', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final searched = DateTime(2026, 12, 15, 9, 5);
    await tester.pumpWidget(
      testApp(
        _line(
          searched: searched,
          display: const DisplayPreferences(timeFormat: TimeFormat.twelveHour),
        ),
      ),
    );

    expect(find.text('Tuesday, December 15, 2026, 9:05 AM'), findsNothing);
    await tester.tap(find.byType(LastSearchedLine));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Tuesday, December 15, 2026, 9:05 AM'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('says as last read with the age of the data while stale', (
    tester,
  ) async {
    final searched = _now.subtract(const Duration(days: 3));
    for (final (age, text) in [
      (
        const Duration(seconds: 10),
        'Last searched 3 days ago, as last read less than a minute ago',
      ),
      (
        const Duration(minutes: 5),
        'Last searched 3 days ago, as last read 5 minutes ago',
      ),
      (
        const Duration(hours: 1),
        'Last searched 3 days ago, as last read 1 hour ago',
      ),
      (
        const Duration(days: 2),
        'Last searched 3 days ago, as last read 2 days ago',
      ),
    ]) {
      await tester.pumpWidget(
        testApp(
          _line(
            searched: searched,
            staleness: Staleness(fetchedAt: _now.subtract(age)),
          ),
        ),
      );

      expect(find.text(text), findsOneWidget);
    }
  });

  testWidgets('a failed read says as last read too', (tester) async {
    await tester.pumpWidget(
      testApp(
        _line(
          staleness: Staleness(
            fetchedAt: _now.subtract(const Duration(minutes: 2)),
            failure: const Unreachable(),
          ),
        ),
      ),
    );

    expect(
      find.text('Never searched, as last read 2 minutes ago'),
      findsOneWidget,
    );
  });

  for (var step = 0; step <= 8; step++) {
    final scale = 1 + step * 0.25;
    for (final (name, searched) in [
      ('never', null),
      ('days', _now.subtract(const Duration(days: 3))),
    ]) {
      testWidgets('is accessible and fits 320 dp at ${scale}x text, $name', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        useScreenSize(tester, narrowWidth);
        useTextScale(tester, scale);
        await tester.pumpWidget(
          testApp(
            Padding(
              padding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                child: _line(
                  searched: searched,
                  staleness: Staleness(
                    fetchedAt: _now.subtract(const Duration(hours: 5)),
                  ),
                ),
              ),
            ),
            textScale: null,
          ),
        );

        expect(tester.takeException(), isNull);
        await expectAccessible(tester);
        expectColourNotAlone(tester);
        semantics.dispose();
      });
    }
  }
}
