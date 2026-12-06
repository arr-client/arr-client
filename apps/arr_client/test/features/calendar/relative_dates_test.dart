library;

import 'package:arr_client/features/calendar/calendar_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'calendar_screen_test.dart' show titles;
import 'support.dart';

const _off = DisplayPreferences(relativeDates: false);

final _noon = DateTime(2026, 11, 26, 12);

void main() {
  testWidgets('agenda headings carry only the date when relative dates are '
      'off', (tester) async {
    final calendar = await CalendarHarness.start(tester, now: _noon);
    calendar
      ..release('Films', 'Film of today', DateTime(2026, 11, 26))
      ..release('Films', 'Film of tomorrow', DateTime(2026, 11, 27), id: 2);

    await calendar.pump(tester, display: _off);

    expect(titles(tester), ['Film of today', 'Film of tomorrow']);
    expect(find.text('Thursday, November 26, 2026'), findsOneWidget);
    expect(find.text('Friday, November 27, 2026'), findsOneWidget);
    expect(find.textContaining('Today'), findsNothing);
    expect(find.textContaining('Tomorrow'), findsNothing);
    await calendar.stop(tester);
  });

  testWidgets('agenda headings say today and tomorrow while relative dates '
      'are on', (tester) async {
    final calendar = await CalendarHarness.start(tester, now: _noon);
    calendar.release('Films', 'Film of today', DateTime(2026, 11, 26));

    await calendar.pump(tester);

    expect(find.text('Today, Thursday, November 26, 2026'), findsOneWidget);
    await calendar.stop(tester);
  });

  testWidgets('the downloaded view heads every day with Downloaded and its '
      'date when relative dates are off', (tester) async {
    final calendar = await CalendarHarness.start(tester, now: _noon);
    calendar
      ..imported('Films', 'Of today', DateTime(2026, 11, 26, 9))
      ..imported('Films', 'Of yesterday', DateTime(2026, 11, 25, 8), id: 2);

    await calendar.pump(tester, tab: CalendarTab.downloaded, display: _off);

    expect(find.text('Thursday, November 26, 2026'), findsOneWidget);
    expect(find.text('Downloaded today'), findsNothing);

    await tester.tap(find.byTooltip('Previous day'));
    await tester.pumpAndSettle();

    expect(find.text('Wednesday, November 25, 2026'), findsOneWidget);
    expect(find.text('Downloaded yesterday'), findsNothing);
    expect(titles(tester), ['Of yesterday']);
    await calendar.stop(tester);
  });
}
