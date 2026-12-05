/// The month with its markers, the week as a guide, the choice of view, and the
/// numbers in view. CI runs this in zones east and west of UTC as well.
library;

import 'package:arr_client/features/calendar/calendar_screen.dart';
import 'package:arr_client/features/calendar/marker_state.dart';
import 'package:arr_client/features/calendar/month_grid.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'calendar_screen_test.dart' show noon, tab, titles;
import 'support.dart';

/// An episode of [show], at the instant it airs in the local day.
void _episode(
  CalendarHarness calendar,
  String show,
  String number,
  DateTime day, {
  required int id,
  ItemState state = ItemState.missing,
  int hour = 20,
}) => calendar.release(
  'Shows',
  '$show - $number - Title',
  DateTime(day.year, day.month, day.day, hour).toUtc(),
  kind: CalendarDateKind.airDate,
  id: id,
  state: state,
  group: show,
  mediaKind: MediaKind.episode,
);

/// The text in view: the guide's names and header, held in place over the
/// cells, also have an invisible copy before it to size their row.
Finder _text(String text) => find.text(text).last;

Finder _inGrid(IconData icon) =>
    find.descendant(of: find.byType(MonthGrid), matching: find.byIcon(icon));

void main() {
  group('the month', () {
    testWidgets('marks each day by its states, by shape and by number', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(tester, now: noon);
      final day = DateTime(2026, 11, 30);
      _episode(calendar, 'Alpha', 'S01E01', day, id: 1);
      _episode(
        calendar,
        'Alpha',
        'S01E02',
        day,
        id: 2,
        state: ItemState.downloaded,
      );
      _episode(
        calendar,
        'Alpha',
        'S01E03',
        day,
        id: 3,
        state: ItemState.downloaded,
      );
      _episode(
        calendar,
        'Alpha',
        'S01E04',
        day,
        id: 4,
        state: ItemState.downloading,
      );
      _episode(
        calendar,
        'Alpha',
        'S01E05',
        day,
        id: 5,
        state: ItemState.unreleased,
      );
      _episode(
        calendar,
        'Beta',
        'S01E01',
        DateTime(2026, 11, 3),
        id: 6,
        state: ItemState.downloaded,
      );

      await calendar.pump(tester, tab: CalendarTab.month);

      expect(
        find.bySemanticsLabel(
          'Monday, November 30, 2026, 5 releases, 1 missing, 1 downloading, '
          '2 downloaded, 1 not yet released',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Tuesday, November 3, 2026, 1 release, 1 downloaded',
        ),
        findsOneWidget,
      );
      // One shape for each state, with its count beside it, as colour is not
      // all that tells them apart.
      expect(_inGrid(Icons.error_outline), findsOneWidget);
      expect(_inGrid(Icons.downloading), findsOneWidget);
      expect(_inGrid(Icons.schedule), findsOneWidget);
      expect(_inGrid(Icons.check_circle), findsNWidgets(2));
      expect(
        find.descendant(of: find.byType(DayMarkers), matching: find.text('2')),
        findsOneWidget,
      );
      // The tooltip says it too.
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Tooltip &&
              widget.message ==
                  '5 releases, 1 missing, 1 downloading, 2 downloaded, '
                      '1 not yet released',
        ),
        findsOneWidget,
      );
      semantics.dispose();
      await calendar.stop(tester);
    });

    testWidgets(
      'shows the days either side of the month, dimmed, with theirs',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final calendar = await CalendarHarness.start(tester, now: noon);
        calendar.release('Films', 'Of December', DateTime(2026, 12, 3));
        calendar.release('Films', 'Of November', DateTime(2026, 11, 20), id: 2);

        await calendar.pump(tester, tab: CalendarTab.month);

        // November 2026 ends on a Monday: the grid goes on to the Saturday.
        expect(
          find.bySemanticsLabel(
            'Thursday, December 3, 2026, 1 release, 1 missing',
          ),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(RegExp('Saturday, December 5, 2026')),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(RegExp('Sunday, December 6, 2026')),
          findsNothing,
        );

        // Tapping one opens it, in its own month.
        await tester.tap(
          find.bySemanticsLabel(
            'Thursday, December 3, 2026, 1 release, 1 missing',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('December 2026'), findsOneWidget);
        expect(titles(tester), ['Of December']);
        semantics.dispose();
        await calendar.stop(tester);
      },
    );

    testWidgets('counts the month in view, not the days either side', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(tester, now: noon);
      calendar
        ..release(
          'Films',
          'One',
          DateTime(2026, 11, 20),
          state: ItemState.downloaded,
        )
        ..release('Films', 'Two', DateTime(2026, 11, 20), id: 2)
        ..release(
          'Films',
          'Three',
          DateTime(2026, 11, 21),
          id: 3,
          state: ItemState.downloaded,
        )
        ..release('Films', 'Next month', DateTime(2026, 12, 3), id: 4);

      await calendar.pump(tester, tab: CalendarTab.month);

      expect(
        find.bySemanticsLabel('In view: 3 releases, 1 missing, 2 downloaded'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          RegExp(r'^Releases for each day of the month.*Most on one day: 2\.'),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('2 downloaded', findRichText: true),
        findsWidgets,
      );
      expect(
        find.textContaining('1 not downloaded', findRichText: true),
        findsOneWidget,
      );
      semantics.dispose();
      await calendar.stop(tester);
    });

    testWidgets('has no chart for a month without releases', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      await calendar.pump(tester, tab: CalendarTab.month);
      expect(find.text('Releases and downloads by day'), findsNothing);
      await calendar.stop(tester);
    });

    testWidgets('holds 300 releases', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      for (var i = 0; i < 300; i++) {
        calendar.release(
          'Films',
          'Film $i',
          DateTime(2026, 11, 1 + i % 30),
          id: i,
          state: ItemState.values[i % ItemState.values.length],
        );
      }
      final watch = Stopwatch()..start();
      await calendar.pump(tester, tab: CalendarTab.month);
      watch.stop();
      expect(tester.takeException(), isNull);
      expect(find.byType(DayMarkers), findsNWidgets(30));
      // Generous: a month is built once, from counts.
      expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
      await calendar.stop(tester);
    });
  });

  group('the week', () {
    testWidgets('has a row for each show and a column for each day', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      // A week, Sunday the 22nd to Saturday the 28th.
      _episode(calendar, 'Beta', 'S02E01', DateTime(2026, 11, 24), id: 1);
      _episode(
        calendar,
        'Alpha',
        'S01E01',
        DateTime(2026, 11, 26),
        id: 2,
        state: ItemState.downloaded,
      );
      _episode(calendar, 'Alpha', 'S01E02', DateTime(2026, 11, 26), id: 3);
      // Not of this week.
      _episode(calendar, 'Gamma', 'S01E01', DateTime(2026, 11, 29), id: 4);

      await calendar.pump(tester, tab: CalendarTab.week);

      expect(find.text('Sun, Nov 22 to Sat, Nov 28'), findsOneWidget);
      expect(calendar.server('Shows').ranges.last, (
        DateTime(2026, 11, 22),
        DateTime(2026, 11, 29),
      ));
      // In order of name, not of day.
      expect(
        tester.getTopLeft(_text('Alpha')).dy,
        lessThan(tester.getTopLeft(_text('Beta')).dy),
      );
      expect(find.text('Gamma'), findsNothing);
      // What a cell says is its number and title, not the show again.
      expect(find.text('S02E01 - Title'), findsOneWidget);
      expect(find.text('S01E01 - Title'), findsOneWidget);
      expect(find.text('S01E02 - Title'), findsOneWidget);
      // Two on a day stay in one cell, under one day.
      expect(
        tester.getTopLeft(find.text('S01E01 - Title')).dx,
        tester.getTopLeft(find.text('S01E02 - Title')).dx,
      );
      // The days run left to right.
      expect(
        tester.getTopLeft(find.text('S02E01 - Title')).dx,
        lessThan(tester.getTopLeft(find.text('S01E01 - Title')).dx),
      );
      // The word for the state is there, not only its colour.
      expect(find.textContaining('· Downloaded'), findsOneWidget);
      expect(find.textContaining('· Missing'), findsNWidgets(2));
      await calendar.stop(tester);
    });

    testWidgets('marks today, and opens an item from its cell', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      _episode(calendar, 'Alpha', 'S01E01', DateTime(2026, 11, 26), id: 2);

      await calendar.pump(tester, tab: CalendarTab.week);

      expect(find.text('Today'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Thu, Nov 26')).dx,
        tester.getTopLeft(find.text('Today')).dx,
      );
      await tester.ensureVisible(find.text('S01E01 - Title'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('S01E01 - Title'));
      await tester.pumpAndSettle();
      expect(
        find.text('placeholder of Alpha - S01E01 - Title'),
        findsOneWidget,
      );
      await calendar.stop(tester);
    });

    testWidgets('has a row for a film, with the kind of its date', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      calendar
        ..release(
          'Films',
          'A film',
          DateTime(2026, 11, 24),
          kind: CalendarDateKind.inCinemas,
        )
        ..release(
          'Films',
          'A film',
          DateTime(2026, 11, 27),
          id: 1,
          state: ItemState.downloaded,
        );

      await calendar.pump(tester, tab: CalendarTab.week);

      // The two dates of one film are in one row.
      expect(find.text('A film'), findsNWidgets(2));
      expect(find.text('In cinemas'), findsOneWidget);
      expect(find.text('Digital release'), findsOneWidget);
      await calendar.stop(tester);
    });

    testWidgets('moves by weeks and goes back to today', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      _episode(calendar, 'Alpha', 'S01E01', DateTime(2026, 12, 1), id: 2);
      await calendar.pump(tester, tab: CalendarTab.week);
      expect(find.text('No releases this week.'), findsOneWidget);

      await tester.tap(find.byTooltip('Next week'));
      await tester.pumpAndSettle();
      expect(find.text('Sun, Nov 29 to Sat, Dec 5'), findsOneWidget);
      expect(find.text('S01E01 - Title'), findsOneWidget);
      expect(calendar.server('Shows').ranges.last, (
        DateTime(2026, 11, 29),
        DateTime(2026, 12, 6),
      ));

      await tester.tap(find.byTooltip('Previous week'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Previous week'));
      await tester.pumpAndSettle();
      expect(find.text('Sun, Nov 15 to Sat, Nov 21'), findsOneWidget);

      await tester.tap(find.byTooltip('Go to today'));
      await tester.pumpAndSettle();
      expect(find.text('Sun, Nov 22 to Sat, Nov 28'), findsOneWidget);
      await calendar.stop(tester);
    });

    testWidgets('keeps its names and its days in view while it scrolls', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      for (var i = 0; i < 30; i++) {
        _episode(
          calendar,
          'Show ${(i + 100).toString().substring(1)}',
          'S01E01',
          DateTime(2026, 11, 22 + i % 7),
          id: i,
        );
      }
      await calendar.pump(tester, tab: CalendarTab.week);

      final name = _text('Show 00');
      final header = _text('Show');
      final firstDay = find.text('Sun, Nov 22');
      final nameLeft = tester.getTopLeft(name).dx;
      final dayLeft = tester.getTopLeft(firstDay).dx;
      final headerTop = tester.getTopLeft(header).dy;

      // Sideways: the days move, the names do not.
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(-250, 0),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(name).dx, nameLeft);
      expect(tester.getTopLeft(header).dx, nameLeft);
      expect(tester.getTopLeft(firstDay).dx, lessThan(dayLeft));

      // Down: the rows move, the days do not.
      final listed = find.descendant(
        of: find.byType(SingleChildScrollView),
        matching: find.byType(ListView),
      );
      await tester.drag(listed.first, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(header).dy, headerTop);
      expect(find.text('Show 00'), findsNothing);
      await calendar.stop(tester);
    });
  });

  group('the choice of view', () {
    testWidgets('is remembered for each profile', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      final first = await calendar.app.activeProfile;
      final second = await calendar.app.addProfile('Other');
      final preferences = calendar.app.services.preferences;

      // Never chosen: the agenda.
      await calendar.pump(tester, tab: null);
      expect(find.text('No releases today.'), findsOneWidget);

      await tab(tester, 'Week');
      expect(await preferences.calendarView(first), 'week');
      expect(await preferences.calendarView(second), isNull);
      await tab(tester, 'Month');
      expect(await preferences.calendarView(first), 'month');

      // Opened again, on the month.
      await calendar.pump(tester, tab: null);
      expect(find.text('November 2026'), findsOneWidget);

      // A view asked for by a link is not stored over it.
      await calendar.pump(tester, tab: CalendarTab.downloaded);
      expect(find.text('Nothing downloaded yet today.'), findsOneWidget);
      expect(await preferences.calendarView(first), 'month');

      // Another profile has its own.
      await preferences.setActiveProfile(second);
      await calendar.pump(tester, tab: null);
      expect(find.text('November 2026'), findsNothing);
      await calendar.stop(tester);
    });

    testWidgets('does not change a view the user has already chosen', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      final first = await calendar.app.activeProfile;
      await calendar.app.services.preferences.saveCalendarView(first, 'week');

      await calendar.pump(tester, tab: null);

      expect(find.text('Sun, Nov 22 to Sat, Nov 28'), findsOneWidget);
      await calendar.stop(tester);
    });

    testWidgets('ignores a name it does not know', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      final first = await calendar.app.activeProfile;
      await calendar.app.services.preferences.saveCalendarView(first, 'year');

      await calendar.pump(tester, tab: null);

      expect(find.text('No releases today.'), findsOneWidget);
      await calendar.stop(tester);
    });
  });

  // The accessibility checks hold the grid, the guide and the numbers to the
  // same bar in both themes: contrast, the size of targets, and that no icon
  // stands for a state by colour alone.
  for (final view in [CalendarTab.month, CalendarTab.week]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('the ${view.name} is accessible at ${scale * 100}% on a '
          'narrow phone', (tester) async {
        final semantics = tester.ensureSemantics();
        final calendar = await CalendarHarness.start(
          tester,
          now: noon,
          size: const Size(320, 640),
        );
        final day = DateTime(2026, 11, 26);
        _episode(calendar, 'A series with a long name', 'S01E01', day, id: 1);
        _episode(
          calendar,
          'A series with a long name',
          'S01E02',
          day,
          id: 2,
          state: ItemState.downloaded,
        );
        _episode(
          calendar,
          'Other',
          'S10E10',
          day,
          id: 3,
          state: ItemState.downloading,
        );
        _episode(
          calendar,
          'Other',
          'S10E11',
          DateTime(2026, 11, 27),
          id: 4,
          state: ItemState.unreleased,
        );
        calendar.release('Films', 'A film', day);

        await calendar.pump(tester, tab: view, textScale: scale);
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester);
        semantics.dispose();
        await calendar.stop(tester);
      });
    }
  }

  testWidgets('a wide window gives the week the width', (tester) async {
    final calendar = await CalendarHarness.start(
      tester,
      now: noon,
      size: const Size(1200, 800),
    );
    _episode(calendar, 'Alpha', 'S01E01', DateTime(2026, 11, 28), id: 2);
    await calendar.pump(tester, tab: CalendarTab.week);

    // Saturday's column reaches the right edge: nothing to scroll sideways.
    expect(tester.getTopLeft(find.text('S01E01 - Title')).dx, greaterThan(900));
    await calendar.stop(tester);
  });

  group('a week that starts on another day', () {
    for (final (name, first, from, to, firstLabel, afterLabel) in [
      (
        'Saturday',
        6,
        DateTime(2026, 10, 31),
        DateTime(2026, 12, 5),
        'Saturday, October 31, 2026',
        'Saturday, December 5, 2026',
      ),
      (
        'Friday',
        5,
        DateTime(2026, 10, 30),
        DateTime(2026, 12, 4),
        'Friday, October 30, 2026',
        'Friday, December 4, 2026',
      ),
      (
        'Monday',
        1,
        DateTime(2026, 10, 26),
        DateTime(2026, 12, 7),
        'Monday, October 26, 2026',
        'Monday, December 7, 2026',
      ),
    ]) {
      testWidgets('on $name reads and shows the weeks of its grid', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final calendar = await CalendarHarness.start(tester, now: noon);
        calendar
          ..release(
            'Films',
            'Of October',
            DateTime(2026, 10, 30),
            state: ItemState.downloaded,
          )
          ..release('Films', 'Of November', DateTime(2026, 11, 20), id: 2);

        await calendar.pump(
          tester,
          tab: CalendarTab.month,
          firstWeekday: first,
        );

        expect(calendar.server('Films').ranges.last, (from, to));
        // The grid starts on the day of the locale and ends the week after the
        // month, a day before the next such day.
        expect(find.bySemanticsLabel(RegExp('^$firstLabel')), findsOneWidget);
        expect(find.bySemanticsLabel(RegExp('^$afterLabel')), findsNothing);
        // Only the month is counted, whatever the grid has either side.
        expect(
          find.bySemanticsLabel('In view: 1 release, 1 missing'),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(RegExp(r'Most on one day: 1\.')),
          findsOneWidget,
        );
        semantics.dispose();
        await calendar.stop(tester);
      });
    }

    testWidgets('on Saturday has its week guide from a Saturday', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: noon);
      _episode(calendar, 'Alpha', 'S01E01', DateTime(2026, 11, 26), id: 2);

      await calendar.pump(tester, tab: CalendarTab.week, firstWeekday: 6);

      expect(find.text('Sat, Nov 21 to Fri, Nov 27'), findsOneWidget);
      expect(calendar.server('Shows').ranges.last, (
        DateTime(2026, 11, 21),
        DateTime(2026, 11, 28),
      ));
      await calendar.stop(tester);
    });
  });

  group('the month summary', () {
    testWidgets('of an empty month says so, and has no chart', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(tester, now: noon);
      calendar.release('Films', 'Next year', DateTime(2027, 3, 3));

      await calendar.pump(tester, tab: CalendarTab.month);

      expect(find.bySemanticsLabel('In view: no releases'), findsOneWidget);
      expect(find.text('Releases and downloads by day'), findsNothing);
      semantics.dispose();
      await calendar.stop(tester);
    });

    testWidgets('leaves out the days shown either side of the month', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(tester, now: noon);
      calendar
        // Shown in the grid of November where weeks start on Monday: the 28th
        // of October and the 3rd of December.
        ..release('Films', 'Before', DateTime(2026, 10, 28))
        ..release('Films', 'Before too', DateTime(2026, 10, 28), id: 2)
        ..release('Films', 'After', DateTime(2026, 12, 3), id: 3)
        ..release(
          'Films',
          'Within',
          DateTime(2026, 11, 10),
          id: 4,
          state: ItemState.downloaded,
        );

      await calendar.pump(tester, tab: CalendarTab.month, firstWeekday: 1);

      expect(
        find.bySemanticsLabel(
          'Wednesday, October 28, 2026, 2 releases, 2 missing',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Thursday, December 3, 2026, 1 release, 1 missing',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('In view: 1 release, 1 downloaded'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'Most on one day: 1\.')),
        findsOneWidget,
      );
      semantics.dispose();
      await calendar.stop(tester);
    });

    testWidgets('charts 300 releases with bars to scale and no overflow', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(
        tester,
        now: noon,
        size: const Size(320, 640),
      );
      // Ten a day, half of them downloaded.
      for (var i = 0; i < 300; i++) {
        calendar.release(
          'Films',
          'Film $i',
          DateTime(2026, 11, 1 + i % 30),
          id: i,
          state: (i ~/ 30).isEven ? ItemState.downloaded : ItemState.missing,
        );
      }
      // The 5th has ten more, all downloaded.
      for (var i = 0; i < 10; i++) {
        calendar.release(
          'Films',
          'Extra $i',
          DateTime(2026, 11, 5),
          id: 1000 + i,
          state: ItemState.downloaded,
        );
      }

      await calendar.pump(tester, tab: CalendarTab.month);

      expect(tester.takeException(), isNull);
      expect(
        find.bySemanticsLabel(
          'In view: 310 releases, 150 missing, 160 downloaded',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'Most on one day: 20\.')),
        findsOneWidget,
      );
      final theme = Theme.of(tester.element(find.byType(Scaffold).first));
      final filled = find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.color == MarkerState.downloaded.color(theme),
      );
      expect(filled, findsNWidgets(30));
      final heights = {
        for (final element in filled.evaluate()) element.size!.height.round(),
      };
      // Of a chart 56 tall, scaled to 20: 5 downloaded on most days, and 15 on the 5th,
      // which is the tallest bar.
      expect(heights, {14, 42});
      semantics.dispose();
      await calendar.stop(tester);
    });
  });

  group('the day beside the month', () {
    testWidgets('is a panel beside the grid in a wide window', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(
        tester,
        now: noon,
        size: const Size(1000, 800),
      );
      calendar.release('Films', 'Film of the 30th', DateTime(2026, 11, 30));
      await calendar.pump(tester, tab: CalendarTab.month);
      expect(find.text('Film of the 30th'), findsNothing);

      await tester.tap(
        find.bySemanticsLabel(
          'Monday, November 30, 2026, 1 release, 1 missing',
        ),
      );
      await tester.pumpAndSettle();

      final grid = tester.getRect(find.byType(MonthGrid));
      final tile = tester.getTopLeft(find.text('Film of the 30th'));
      expect(tile.dx, greaterThan(grid.right - 1));
      expect(find.text('Monday, November 30, 2026'), findsOneWidget);
      semantics.dispose();
      await calendar.stop(tester);
    });

    testWidgets('is a list under the grid on a phone', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(tester, now: noon);
      calendar.release('Films', 'Film of the 30th', DateTime(2026, 11, 30));
      await calendar.pump(tester, tab: CalendarTab.month);

      await tester.tap(
        find.bySemanticsLabel(
          'Monday, November 30, 2026, 1 release, 1 missing',
        ),
      );
      await tester.pumpAndSettle();

      final grid = tester.getRect(find.byType(MonthGrid));
      expect(
        tester.getTopLeft(find.text('Film of the 30th')).dy,
        greaterThan(grid.bottom - 1),
      );
      semantics.dispose();
      await calendar.stop(tester);
    });
  });
}
