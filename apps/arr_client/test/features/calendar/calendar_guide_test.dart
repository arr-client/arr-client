@TestOn('linux || mac-os')
library;

import 'dart:async';

import 'package:arr_client/features/calendar/calendar_screen.dart';
import 'package:arr_client/features/calendar/guide_rows.dart';
import 'package:arr_client/features/calendar/not_in_library_tiles.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import 'calendar_screen_test.dart' show titles, top;
import 'calendar_status_test.dart' show slotOf;
import 'device_zone.dart';
import 'search_commands.dart';
import 'support.dart';

DateTime stamp(int day, int hour, [int minute = 0]) =>
    DateTime(2026, 11, day, hour, minute);

DateTime at(int hour, [int minute = 0]) => stamp(26, hour, minute);

var _ids = 1000;

void episode(
  CalendarHarness calendar,
  String title,
  DateTime when, {
  EpisodeSlot? slot,
  String service = 'Shows',
}) => calendar.release(
  service,
  title,
  when.toUtc(),
  kind: CalendarDateKind.airDate,
  id: _ids++,
  group: title,
  mediaKind: MediaKind.episode,
  slot: slot ?? slotOf(),
);

void film(
  CalendarHarness calendar,
  String title, {
  int day = 26,
  String service = 'Films',
}) => calendar.release(service, title, stamp(day, 0), id: _ids++);

Finder get _agenda => find.byType(ListView).first;

bool inView(WidgetTester tester, Finder finder) {
  if (finder.evaluate().isEmpty) return false;
  final rect = tester.getRect(finder.first);
  final view = tester.getRect(_agenda);
  return rect.top >= view.top && rect.bottom <= view.bottom;
}

Finder get _tonight => find.widgetWithText(ChoiceChip, 'Tonight');

Finder _rail(String time) =>
    find.descendant(of: find.byType(GuideRow), matching: find.text(time));

double _offset(WidgetTester tester) => tester
    .state<ScrollableState>(find.byType(Scrollable).at(1))
    .position
    .pixels;

void crowd(CalendarHarness calendar, {int evening = 0}) {
  for (var i = 0; i < 24; i++) {
    episode(calendar, 'Aired $i', at(0, 5).add(Duration(minutes: 50 * i)));
  }
  for (var i = 0; i < evening; i++) {
    episode(calendar, 'Evening $i', at(17, 5).add(Duration(minutes: 20 * i)));
  }
  episode(calendar, 'Next Show', at(23, 50));
  episode(calendar, 'Later Show', stamp(27, 0, 20));
  for (var i = 0; i < 12; i++) {
    film(calendar, 'Tomorrow film $i', day: 27);
  }
}

void main() {
  tearDown(() => setDeviceZone(startZone));

  group('the Now line', () {
    testWidgets('sits between what has aired and what is next', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      episode(calendar, 'Later Show', at(22));
      episode(calendar, 'Aired Show', at(20));

      await calendar.pump(tester);

      expect(find.byType(NowLine), findsOneWidget);
      expect(find.text('Now'), findsOneWidget);
      expect(top(tester, 'Aired Show'), lessThan(top(tester, 'Now')));
      expect(top(tester, 'Now'), lessThan(top(tester, 'Later Show')));
      await calendar.stop(tester);
    });

    for (final (zone, year, month, day) in [
      ('Pacific/Kiritimati', 2026, 11, 26),
      ('America/Los_Angeles', 2026, 11, 26),
      ('America/Los_Angeles', 2026, 11, 1),
      ('America/Los_Angeles', 2026, 3, 8),
      ('Asia/Kathmandu', 2026, 11, 26),
    ]) {
      testWidgets('is placed the same in $zone on $month/$day', (tester) async {
        setDeviceZone(zone);
        final clock = DateTime(year, month, day, 12);
        final calendar = await CalendarHarness.start(tester, now: clock);
        episode(calendar, 'Morning Show', DateTime(year, month, day, 10));
        episode(calendar, 'Afternoon Show', DateTime(year, month, day, 14));

        await calendar.pump(tester);

        expect(top(tester, 'Morning Show'), lessThan(top(tester, 'Now')));
        expect(top(tester, 'Now'), lessThan(top(tester, 'Afternoon Show')));
        expect(_rail('10:00 AM'), findsOneWidget);
        expect(_rail('2:00 PM'), findsOneWidget);
        await calendar.stop(tester);
      });
    }

    testWidgets('an item at the exact minute of now is next', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      episode(calendar, 'Just aired', at(20, 59));
      episode(calendar, 'Starting now', at(21));
      episode(calendar, 'Soon', at(21, 1));

      await calendar.pump(tester);

      expect(top(tester, 'Just aired'), lessThan(top(tester, 'Now')));
      expect(top(tester, 'Now'), lessThan(top(tester, 'Starting now')));
      expect(top(tester, 'Starting now'), lessThan(top(tester, 'Soon')));
      await calendar.stop(tester);
    });

    testWidgets('at the first minute of the day nothing has aired', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: at(0));
      episode(calendar, 'Past midnight', at(0, 1));
      episode(calendar, 'Evening Show', at(20));

      await calendar.pump(tester);

      expect(top(tester, 'Now'), lessThan(top(tester, 'Past midnight')));
      expect(top(tester, 'Now'), lessThan(top(tester, 'Evening Show')));
      expect(
        find.byWidgetPredicate(
          (w) => w is Opacity && w.opacity == guideDimmedOpacity,
        ),
        findsNothing,
      );
      await calendar.stop(tester);
    });

    testWidgets('in the last minute of the day everything has aired', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: at(23, 59));
      episode(calendar, 'Morning Show', at(9));
      episode(calendar, 'Late Show', at(23, 58));

      await calendar.pump(tester);

      expect(top(tester, 'Late Show'), lessThan(top(tester, 'Now')));
      expect(top(tester, 'Morning Show'), lessThan(top(tester, 'Now')));
      await calendar.stop(tester);
    });

    testWidgets('moves with the clock and not more than once a minute', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: DateTime(2026, 11, 26, 21, 0, 5),
      );
      episode(calendar, 'Aired Show', at(20));
      episode(calendar, 'Starting at 21:02', at(21, 2));
      await calendar.pump(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(CalendarScreen)),
      );
      var changes = 0;
      final listening = container.listen(nowProvider, (_, _) => changes++);
      addTearDown(listening.close);
      expect(top(tester, 'Now'), lessThan(top(tester, 'Starting at 21:02')));

      for (final seconds in [20, 35, 50]) {
        calendar.now = DateTime(2026, 11, 26, 21, 0, seconds);
        await tester.pump(const Duration(seconds: 31));
      }
      expect(changes, 0);

      calendar.now = DateTime(2026, 11, 26, 21, 1, 10);
      await tester.pump(const Duration(seconds: 31));
      expect(changes, 1);
      expect(top(tester, 'Now'), lessThan(top(tester, 'Starting at 21:02')));

      calendar.now = DateTime(2026, 11, 26, 21, 3, 10);
      await tester.pump(const Duration(seconds: 31));
      expect(changes, 2);
      expect(top(tester, 'Starting at 21:02'), lessThan(top(tester, 'Now')));
      await calendar.stop(tester);
    });

    testWidgets('is absent when today has nothing with a time', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      film(calendar, 'Film of today');
      film(calendar, 'Film of tomorrow', day: 27);
      await calendar.pump(tester);

      expect(find.byType(NowLine), findsNothing);
      expect(find.byType(GuideRow), findsNothing);
      expect(find.text('All day'), findsNothing);
      expect(titles(tester), ['Film of today', 'Film of tomorrow']);
      await calendar.stop(tester);
    });

    testWidgets('is spoken with the time', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(tester, now: at(21, 5));
      episode(calendar, 'Aired Show', at(20));
      episode(calendar, 'Later Show', at(22));
      await calendar.pump(tester);

      expect(find.bySemanticsLabel('Now, 9:05 PM'), findsOneWidget);
      semantics.dispose();
      await calendar.stop(tester);
    });
  });

  group('the time rail', () {
    testWidgets('carries the time of an episode with a time', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      episode(calendar, 'Aired Show', at(20));
      episode(calendar, 'Later Show', at(22, 30));
      await calendar.pump(tester);

      expect(_rail('8:00 PM'), findsOneWidget);
      expect(_rail('10:30 PM'), findsOneWidget);
      expect(find.byType(GuideRow), findsNWidgets(2));
      await calendar.stop(tester);
    });

    testWidgets('follows the 24-hour setting', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      episode(calendar, 'Aired Show', at(20));
      episode(calendar, 'Later Show', at(22, 30));
      await calendar.pump(
        tester,
        display: const DisplayPreferences(
          timeFormat: TimeFormat.twentyFourHour,
        ),
      );

      expect(_rail('20:00'), findsOneWidget);
      expect(_rail('22:30'), findsOneWidget);
      expect(_rail('8:00 PM'), findsNothing);
      await calendar.stop(tester);
    });

    testWidgets('is not read twice by a screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(tester, now: at(21));
      episode(calendar, 'Later Show', at(22));
      await calendar.pump(tester);

      expect(find.bySemanticsLabel(RegExp('10:00 PM · Shows')), findsOneWidget);
      final spoken = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ].join('\n');
      expect('10:00 PM'.allMatches(spoken), hasLength(1), reason: spoken);
      semantics.dispose();
      await calendar.stop(tester);
    });

    testWidgets('takes the tone of the tile for every state', (tester) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(12),
        size: const Size(400, 1600),
      );
      episode(calendar, 'Done', at(8), slot: slotOf(hasFile: true));
      episode(calendar, 'Fetching', at(9), slot: slotOf(downloading: true));
      episode(calendar, 'Gone', at(10));
      episode(calendar, 'On air', at(11, 30));
      episode(calendar, 'Soon', at(20));
      await calendar.pump(tester);

      final tones = <Color>{};
      expect(find.byType(GuideRow), findsNWidgets(5));
      for (final row in tester.widgetList<GuideRow>(find.byType(GuideRow))) {
        final rowFinder = find.byWidget(row);
        final time = find.descendant(
          of: rowFinder,
          matching: find.byWidgetPredicate(
            (w) => w is Text && (w.data ?? '').contains(':'),
          ),
        );
        final rail = tester.widget<DecoratedBox>(
          find
              .ancestor(of: time.first, matching: find.byType(DecoratedBox))
              .first,
        );
        final tile = tester.widget<ListTile>(
          find.descendant(of: rowFinder, matching: find.byType(ListTile)),
        );
        final colour = (rail.decoration as BoxDecoration).color;
        expect(colour, tile.tileColor, reason: row.release.event.title);
        tones.add(colour!);
      }
      expect(tones.length, 5);
      await calendar.stop(tester);
    });

    testWidgets('takes the most urgent tone of a collapsed group', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(12),
        size: const Size(400, 1000),
      );
      final profile = await calendar.app.activeProfile;
      await calendar.app.services.preferences.saveCalendarOptions(
        profile,
        const CalendarOptions(collapse: true),
      );
      for (final (title, hour, file) in [
        ('Group - S01E01', 8, true),
        ('Group - S01E02', 9, false),
        ('Group - S01E03', 20, true),
      ]) {
        calendar.release(
          'Shows',
          title,
          at(hour).toUtc(),
          kind: CalendarDateKind.airDate,
          id: _ids++,
          group: 'Group',
          mediaKind: MediaKind.episode,
          slot: slotOf(hasFile: file, series: 5),
        );
      }
      await calendar.pump(tester);

      expect(find.byType(GuideRow), findsOneWidget);
      final colours = ItemStateColors.ofContext(
        tester.element(find.byType(GuideRow)),
      );
      final tile = tester.widget<ListTile>(find.byType(ListTile));
      expect(tile.tileColor, colours.missing.container);
      final rail = tester.widget<DecoratedBox>(
        find
            .ancestor(of: _rail('8:00 AM'), matching: find.byType(DecoratedBox))
            .first,
      );
      expect((rail.decoration as BoxDecoration).color, tile.tileColor);
      await calendar.stop(tester);
    });

    testWidgets('takes the tone of the state of an item without a slot', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: at(12));
      calendar.release(
        'Shows',
        'Plain episode',
        at(20).toUtc(),
        kind: CalendarDateKind.airDate,
        id: _ids++,
        state: ItemState.downloaded,
        mediaKind: MediaKind.episode,
      );
      await calendar.pump(tester);

      final colours = ItemStateColors.ofContext(
        tester.element(find.byType(GuideRow)),
      );
      final rail = tester.widget<DecoratedBox>(
        find
            .ancestor(of: _rail('8:00 PM'), matching: find.byType(DecoratedBox))
            .first,
      );
      expect(
        (rail.decoration as BoxDecoration).color,
        colours.downloaded.container,
      );
      await calendar.stop(tester);
    });

    testWidgets('stays beside the tile on a phone and above it at large text', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: at(12));
      episode(calendar, 'Later Show', at(12, 30));
      await calendar.pump(tester);
      var rail = tester.getRect(_rail('12:30 PM'));
      var tile = tester.getRect(find.byType(ListTile).first);
      expect(rail.right, lessThanOrEqualTo(tile.left + 1));
      final line = rail.height;

      await calendar.pump(tester, textScale: 1.3);
      rail = tester.getRect(_rail('12:30 PM'));
      tile = tester.getRect(find.byType(ListTile).first);
      expect(rail.right, lessThanOrEqualTo(tile.left + 1));
      expect(rail.height, lessThan(line * 1.5));

      await calendar.pump(tester, textScale: 1.31);
      rail = tester.getRect(_rail('12:30 PM'));
      tile = tester.getRect(find.byType(ListTile).first);
      expect(rail.bottom, lessThanOrEqualTo(tile.top + 1));
      await calendar.stop(tester);
    });
  });

  group('what has aired', () {
    testWidgets('is dimmed and still listed, and what is next is not', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      episode(calendar, 'Aired Show', at(20));
      episode(calendar, 'Later Show', at(22));
      await calendar.pump(tester);

      final dimmed = find.byWidgetPredicate(
        (w) => w is Opacity && w.opacity == guideDimmedOpacity,
      );
      expect(titles(tester), ['Aired Show', 'Later Show']);
      expect(dimmed, findsOneWidget);
      expect(
        find.descendant(of: dimmed, matching: find.text('Aired Show')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dimmed, matching: find.text('Later Show')),
        findsNothing,
      );
      await calendar.stop(tester);
    });

    testWidgets('dims nothing on another day', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      episode(calendar, 'Later Show', at(22));
      episode(calendar, 'Tomorrow Show', stamp(27, 8));
      await calendar.pump(tester);

      expect(
        find.byWidgetPredicate(
          (w) => w is Opacity && w.opacity == guideDimmedOpacity,
        ),
        findsNothing,
      );
      expect(find.byType(GuideRow), findsOneWidget);
      await calendar.stop(tester);
    });
  });

  group('the All day group', () {
    testWidgets('holds what has no time and comes before the rail', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(21),
        size: const Size(400, 1600),
      );
      episode(calendar, 'Later Show', at(22));
      episode(calendar, 'Aired Show', at(20));
      film(calendar, 'Film of today');
      calendar.release(
        'Films',
        'Album of today',
        stamp(26, 0),
        id: 7,
        kind: CalendarDateKind.releaseDate,
        mediaKind: MediaKind.album,
      );
      await calendar.pump(tester);

      expect(find.text('All day'), findsOneWidget);
      expect(top(tester, 'All day'), lessThan(top(tester, 'Film of today')));
      expect(top(tester, 'Film of today'), lessThan(top(tester, 'Aired Show')));
      expect(
        top(tester, 'Album of today'),
        lessThan(top(tester, 'Aired Show')),
      );
      expect(
        find.descendant(
          of: find.byType(GuideRow),
          matching: find.text('Film of today'),
        ),
        findsNothing,
      );
      expect(find.byType(GuideRow), findsNWidgets(2));
      expect(titles(tester), [
        'Film of today',
        'Album of today',
        'Aired Show',
        'Later Show',
      ]);
      await calendar.stop(tester);
    });

    testWidgets('is only named when today also has times', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      film(calendar, 'Film of today');
      await calendar.pump(tester);

      expect(find.text('All day'), findsNothing);
      expect(find.text('Film of today'), findsOneWidget);
      await calendar.stop(tester);
    });

    testWidgets('keeps the days after today as they were', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      episode(calendar, 'Later Show', at(22));
      film(calendar, 'Film of tomorrow', day: 27);
      episode(calendar, 'Show of tomorrow', stamp(27, 20));
      await calendar.pump(tester);

      expect(find.text('All day'), findsNothing);
      expect(titles(tester), [
        'Later Show',
        'Film of tomorrow',
        'Show of tomorrow',
      ]);
      expect(find.byType(GuideRow), findsOneWidget);
      await calendar.stop(tester);
    });

    testWidgets('holds a title not in the library released today', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(12),
        names: const ['Shows'],
        withSeerr: true,
      );
      final profile = await calendar.app.activeProfile;
      await calendar.app.services.preferences.saveCalendarOptions(
        profile,
        const CalendarOptions(showNotInLibrary: true),
      );
      calendar.seerr!.movies([upcoming(7, 'Far Film', stamp(26, 0))]);
      episode(calendar, 'Later Show', at(20));
      episode(calendar, 'Aired Show', at(9));

      await calendar.pump(tester);

      expect(find.text('All day'), findsOneWidget);
      expect(find.byType(NotInLibraryTile), findsOneWidget);
      expect(top(tester, 'All day'), lessThan(top(tester, 'Far Film')));
      expect(top(tester, 'Far Film'), lessThan(top(tester, 'Aired Show')));

      await tester.tap(_tonight);
      await tester.pumpAndSettle();

      expect(find.text('Far Film'), findsNothing);
      expect(find.byType(NotInLibraryTile), findsNothing);
      expect(find.text('All day'), findsNothing);
      expect(find.text('Later Show'), findsOneWidget);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 11));
      await calendar.stop(tester);
    });
  });

  group('the order of a day', () {
    testWidgets('is by time whatever the order of the answers', (tester) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(6),
        size: const Size(400, 1600),
      );
      episode(calendar, 'Third', at(22));
      episode(calendar, 'First', at(9));
      episode(calendar, 'Second', at(14), service: 'Films');
      episode(calendar, 'Tomorrow first', stamp(27, 0, 30));
      film(calendar, 'Film of today');
      await calendar.pump(tester);

      expect(titles(tester), [
        'Film of today',
        'First',
        'Second',
        'Third',
        'Tomorrow first',
      ]);
      expect(
        top(tester, 'Third'),
        lessThan(top(tester, 'Tomorrow, Friday, November 27, 2026')),
      );
      await calendar.stop(tester);
    });
  });

  group('Tonight', () {
    testWidgets('lists from 17:00 until midnight and nothing else', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(12),
        size: const Size(400, 1600),
      );
      episode(calendar, 'Too early', at(16, 59));
      episode(calendar, 'Edge in', at(17));
      episode(calendar, 'Edge late', at(23, 59));
      episode(calendar, 'Midnight out', stamp(27, 0));
      episode(calendar, 'Tomorrow evening', stamp(27, 20));
      film(calendar, 'Film of today');
      await calendar.pump(tester);
      expect(titles(tester), hasLength(6));

      await tester.tap(_tonight);
      await tester.pumpAndSettle();

      expect(titles(tester), ['Edge in', 'Edge late']);
      expect(tester.widget<ChoiceChip>(_tonight).selected, isTrue);
      expect(find.textContaining('Tomorrow'), findsNothing);
      expect(find.text('Nothing on tonight'), findsNothing);

      await tester.tap(_tonight);
      await tester.pumpAndSettle();

      expect(titles(tester), hasLength(6));
      expect(tester.widget<ChoiceChip>(_tonight).selected, isFalse);
      await calendar.stop(tester);
    });

    testWidgets('keeps the Now line and what has aired this evening', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      episode(calendar, 'Morning Show', at(8));
      episode(calendar, 'Dinner Show', at(18));
      episode(calendar, 'Late Show', at(22));
      await calendar.pump(tester);

      await tester.tap(_tonight);
      await tester.pumpAndSettle();

      expect(titles(tester), ['Dinner Show', 'Late Show']);
      expect(top(tester, 'Dinner Show'), lessThan(top(tester, 'Now')));
      expect(top(tester, 'Now'), lessThan(top(tester, 'Late Show')));
      await calendar.stop(tester);
    });

    testWidgets('says so and offers the next day that has something', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: at(12));
      episode(calendar, 'Morning Show', at(9));
      episode(calendar, 'Day after', stamp(28, 20));
      episode(calendar, 'Next evening', stamp(27, 20));
      film(calendar, 'Film of today');
      await calendar.pump(tester);

      await tester.tap(_tonight);
      await tester.pumpAndSettle();

      expect(find.text('Nothing on tonight'), findsOneWidget);
      expect(titles(tester), isEmpty);
      final next = find.widgetWithText(
        OutlinedButton,
        'Show Friday, November 27, 2026',
      );
      expect(next, findsOneWidget);

      await tester.tap(next);
      await tester.pumpAndSettle();

      expect(tester.widget<ChoiceChip>(_tonight).selected, isFalse);
      expect(find.text('Nothing on tonight'), findsNothing);
      expect(find.text('Next evening'), findsOneWidget);
      await calendar.stop(tester);
    });

    testWidgets('the offer jumps to a day far down the list', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: at(12));
      for (var i = 0; i < 20; i++) {
        episode(
          calendar,
          'Morning $i',
          at(0, 5).add(Duration(minutes: 20 * i)),
        );
      }
      for (var i = 0; i < 14; i++) {
        episode(
          calendar,
          'Day after $i',
          stamp(27, 1).add(Duration(minutes: i)),
        );
      }
      episode(calendar, 'Far evening', stamp(30, 20));
      await calendar.pump(tester);

      await tester.tap(_tonight);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(OutlinedButton, 'Show Friday, November 27, 2026'),
      );
      await tester.pumpAndSettle();

      expect(inView(tester, find.text('Day after 0')), isTrue);
      expect(inView(tester, find.text('Morning 0')), isFalse);
      await calendar.stop(tester);
    });

    testWidgets('offers no day when nothing is coming', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: at(12));
      episode(calendar, 'Morning Show', at(9));
      await calendar.pump(tester);

      await tester.tap(_tonight);
      await tester.pumpAndSettle();

      expect(find.text('Nothing on tonight'), findsOneWidget);
      expect(find.textContaining('Show Friday'), findsNothing);
      expect(find.textContaining('Nothing is coming'), findsNothing);
      expect(find.byType(OutlinedButton), findsOneWidget);
      await calendar.stop(tester);
    });

    testWidgets('is offered next to the service filters', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: at(12));
      await calendar.pump(tester);

      expect(_tonight, findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Films'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Shows'), findsOneWidget);
      expect(
        (tester.getCenter(_tonight).dy -
                tester.getCenter(find.widgetWithText(FilterChip, 'Films')).dy)
            .abs(),
        lessThan(60),
      );
      await calendar.stop(tester);
    });

    testWidgets('is not offered when no service has a calendar', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(12),
        names: const [],
      );
      await calendar.pump(tester);

      expect(_tonight, findsNothing);
      expect(find.byType(NowLine), findsNothing);
      await calendar.stop(tester);
    });

    testWidgets('is offered with one service and no filters', (tester) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(12),
        names: const ['Shows'],
      );
      await calendar.pump(tester);

      expect(_tonight, findsOneWidget);
      expect(find.byType(FilterChip), findsNothing);
      await calendar.stop(tester);
    });

    testWidgets('only lists the services that are shown', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: at(12));
      episode(calendar, 'Show evening', at(20));
      episode(calendar, 'Film evening', at(21), service: 'Films');
      await calendar.pump(tester);
      await tester.tap(_tonight);
      await tester.pumpAndSettle();
      expect(titles(tester), ['Show evening', 'Film evening']);

      await tester.tap(find.widgetWithText(FilterChip, 'Films'));
      await tester.pumpAndSettle();

      expect(titles(tester), ['Show evening']);
      await calendar.stop(tester);
    });

    testWidgets('is 48 dp tall and wide', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: at(12));
      await calendar.pump(tester);

      final size = tester.getSize(_tonight);
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
      await calendar.stop(tester);
    });
  });

  group('scrolling to what is next', () {
    testWidgets('on open puts the first item at or after now on screen', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(23, 45),
        size: const Size(400, 600),
      );
      crowd(calendar);

      await calendar.pump(tester);

      expect(inView(tester, find.text('Next Show')), isTrue);
      expect(inView(tester, find.byType(NowLine)), isTrue);
      expect(inView(tester, find.text('Aired 0')), isFalse);
      expect(_offset(tester), greaterThan(0));
      await calendar.stop(tester);
    });

    testWidgets('on open keeps the top when nothing has a time today', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(23, 45),
        size: const Size(400, 600),
      );
      for (var i = 0; i < 30; i++) {
        film(calendar, 'Film $i');
      }
      await calendar.pump(tester);

      expect(_offset(tester), 0);
      expect(inView(tester, find.text('Film 0')), isTrue);
      await calendar.stop(tester);
    });

    testWidgets('does not open later on what appears after a refresh', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(21),
        size: const Size(400, 600),
      );
      for (var i = 0; i < 30; i++) {
        film(calendar, 'Film $i');
      }
      await calendar.pump(tester);
      expect(_offset(tester), 0);

      for (var i = 0; i < 24; i++) {
        episode(calendar, 'Aired $i', at(0, 5).add(Duration(minutes: 50 * i)));
      }
      episode(calendar, 'Next Show', at(21, 30));
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(_offset(tester), 0);
      expect(inView(tester, find.text('Film 0')), isTrue);
      await calendar.stop(tester);
    });

    testWidgets('on a filter change brings it back on screen', (tester) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(23, 45),
        size: const Size(400, 600),
      );
      crowd(calendar);
      await calendar.pump(tester);
      await tester.drag(_agenda, const Offset(0, 4000));
      await tester.pumpAndSettle();
      expect(inView(tester, find.text('Next Show')), isFalse);

      await tester.tap(find.widgetWithText(FilterChip, 'Films'));
      await tester.pumpAndSettle();

      expect(inView(tester, find.text('Next Show')), isTrue);

      await tester.drag(_agenda, const Offset(0, 4000));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'Films'));
      await tester.pumpAndSettle();

      expect(inView(tester, find.text('Next Show')), isTrue);
      await calendar.stop(tester);
    });

    testWidgets('on a filter change comes back from far below too', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(23, 45),
        size: const Size(400, 600),
      );
      crowd(calendar);
      for (var i = 0; i < 30; i++) {
        episode(calendar, 'Tail $i', stamp(27, 8).add(Duration(minutes: i)));
      }
      await calendar.pump(tester);
      for (var i = 0; i < 3; i++) {
        await tester.drag(_agenda, const Offset(0, -6000));
        await tester.pumpAndSettle();
      }
      expect(inView(tester, find.text('Next Show')), isFalse);

      await tester.tap(find.widgetWithText(FilterChip, 'Films'));
      await tester.pumpAndSettle();

      expect(inView(tester, find.text('Next Show')), isTrue);
      await calendar.stop(tester);
    });

    testWidgets('keeps the filters in reach once it has scrolled', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(23, 45),
        size: const Size(400, 600),
      );
      crowd(calendar);
      await calendar.pump(tester);

      expect(_offset(tester), greaterThan(0));
      final chip = tester.getRect(_tonight);
      expect(chip.bottom, lessThanOrEqualTo(tester.getRect(_agenda).top + 1));
      expect(chip.top, greaterThan(tester.getRect(find.byType(AppBar)).bottom));
      await tester.tap(_tonight);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(_tonight).selected, isTrue);
      await calendar.stop(tester);
    });

    testWidgets('pins the filters up to 130% text and not above', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(23, 45),
        size: const Size(400, 640),
      );
      crowd(calendar);
      await calendar.pump(tester, textScale: 1.3);

      expect(_offset(tester), greaterThan(0));
      expect(_tonight, findsOneWidget);
      expect(
        tester.getRect(_tonight).bottom,
        lessThanOrEqualTo(tester.getRect(_agenda).top + 1),
      );

      await calendar.pump(tester, textScale: 1.31);

      expect(_offset(tester), greaterThan(0));
      expect(_tonight, findsNothing);
      await calendar.stop(tester);
    });

    testWidgets('lets the filters scroll away at large text', (tester) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(23, 45),
        size: const Size(320, 640),
      );
      crowd(calendar);
      await calendar.pump(tester, textScale: 2);

      expect(_offset(tester), greaterThan(0));
      expect(_tonight, findsNothing);
      for (var i = 0; i < 4; i++) {
        await tester.drag(_agenda, const Offset(0, 4000));
        await tester.pumpAndSettle();
      }
      expect(_tonight, findsOneWidget);
      await calendar.stop(tester);
    });

    testWidgets('on Tonight brings it back on screen', (tester) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(23, 45),
        size: const Size(400, 400),
      );
      crowd(calendar, evening: 18);
      await calendar.pump(tester);
      await tester.drag(_agenda, const Offset(0, 4000));
      await tester.pumpAndSettle();
      expect(inView(tester, find.text('Next Show')), isFalse);

      await tester.tap(_tonight);
      await tester.pumpAndSettle();

      expect(inView(tester, find.text('Next Show')), isTrue);
      expect(inView(tester, find.byType(NowLine)), isTrue);
      await calendar.stop(tester);
    });

    testWidgets('does not pull the list back once the person has scrolled', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(23, 45),
        size: const Size(400, 600),
      );
      crowd(calendar);
      await calendar.pump(tester);
      await tester.drag(_agenda, const Offset(0, 300));
      await tester.pumpAndSettle();
      final before = _offset(tester);

      calendar.now = at(23, 46);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(_offset(tester), before);
      await calendar.stop(tester);
    });

    testWidgets('does not open on the next item once the person scrolled', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(21),
        size: const Size(400, 600),
      );
      for (var i = 0; i < 30; i++) {
        film(calendar, 'Film $i');
      }
      final held = Completer<void>();
      calendar.server('Shows').held = held;
      for (var i = 0; i < 24; i++) {
        episode(calendar, 'Aired $i', at(0, 5).add(Duration(minutes: 50 * i)));
      }
      episode(calendar, 'Next Show', at(21, 30));
      await calendar.pump(tester, settle: false);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.drag(_agenda, const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(seconds: 1));
      final before = _offset(tester);
      expect(before, greaterThan(0));

      held.complete();
      await tester.pumpAndSettle();

      expect(_offset(tester), before);
      expect(inView(tester, find.text('Next Show')), isFalse);
      await calendar.stop(tester);
    });

    testWidgets('does not follow the line when the clock moves it down', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(23, 45),
        size: const Size(400, 600),
      );
      crowd(calendar);
      await calendar.pump(tester);
      final before = _offset(tester);
      final line = tester.getTopLeft(find.byType(NowLine)).dy;

      calendar.now = at(23, 51);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(find.byType(NowLine)).dy, greaterThan(line));
      expect(_offset(tester), before);
      await calendar.stop(tester);
    });

    testWidgets('does not open on the next item while a finger is moving', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(21),
        size: const Size(400, 600),
      );
      for (var i = 0; i < 30; i++) {
        film(calendar, 'Film $i');
      }
      final held = Completer<void>();
      calendar.server('Shows').held = held;
      for (var i = 0; i < 24; i++) {
        episode(calendar, 'Aired $i', at(0, 5).add(Duration(minutes: 50 * i)));
      }
      episode(calendar, 'Next Show', at(21, 30));
      await calendar.pump(tester, settle: false);
      await tester.pump(const Duration(milliseconds: 50));
      final finger = await tester.startGesture(tester.getCenter(_agenda));
      await finger.moveBy(const Offset(0, -100));
      await tester.pump(const Duration(milliseconds: 50));
      await finger.moveBy(const Offset(0, -100));
      await tester.pump(const Duration(milliseconds: 50));
      final before = _offset(tester);
      expect(before, greaterThan(0));

      held.complete();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));

      expect(_offset(tester), before);
      await finger.up();
      await tester.pumpAndSettle();
      expect(inView(tester, find.text('Next Show')), isFalse);
      await calendar.stop(tester);
    });

    testWidgets('opens on the next item when the data arrives late', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(21),
        size: const Size(400, 600),
      );
      for (var i = 0; i < 30; i++) {
        film(calendar, 'Film $i');
      }
      final held = Completer<void>();
      calendar.server('Shows').held = held;
      for (var i = 0; i < 24; i++) {
        episode(calendar, 'Aired $i', at(0, 5).add(Duration(minutes: 50 * i)));
      }
      episode(calendar, 'Next Show', at(21, 30));
      await calendar.pump(tester, settle: false);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(NowLine), findsNothing);

      held.complete();
      await tester.pumpAndSettle();

      expect(inView(tester, find.text('Next Show')), isTrue);
      await calendar.stop(tester);
    });

    testWidgets('does not move when a pull to refresh brings the same list', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(23, 45),
        size: const Size(400, 600),
      );
      crowd(calendar);
      await calendar.pump(tester);
      final before = _offset(tester);

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(_offset(tester), before);
      await calendar.stop(tester);
    });
  });

  group('the states of the agenda', () {
    testWidgets('while it loads it offers Tonight and claims nothing', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      final held = Completer<void>();
      calendar.server('Shows').held = held;
      calendar.server('Films').held = held;
      episode(calendar, 'Later Show', at(22));

      await calendar.pump(tester, settle: false);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(NowLine), findsNothing);
      expect(find.text('All day'), findsNothing);
      expect(_tonight, findsOneWidget);
      held.complete();
      await tester.pumpAndSettle();
      expect(find.byType(NowLine), findsOneWidget);
      await calendar.stop(tester);
    });

    testWidgets('when every service fails there is no line and no crash', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      calendar.server('Films').failure = const Unreachable();
      calendar.server('Shows').failure = const ServerError(statusCode: 500);
      episode(calendar, 'Later Show', at(22));

      await calendar.pump(tester);

      expect(find.text('Retry'), findsNWidgets(2));
      expect(find.byType(NowLine), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tap(_tonight);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Retry'), findsNWidgets(2));
      await calendar.stop(tester);
    });

    testWidgets('after a failed refresh the stale list keeps its line', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      episode(calendar, 'Aired Show', at(20));
      episode(calendar, 'Later Show', at(22));
      await calendar.pump(tester);

      calendar.server('Shows').failure = const Unreachable();
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.byType(NowLine), findsOneWidget);
      expect(top(tester, 'Aired Show'), lessThan(top(tester, 'Now')));
      expect(top(tester, 'Now'), lessThan(top(tester, 'Later Show')));
      await calendar.stop(tester);
    });

    testWidgets('a day with nothing says so and has no line', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      episode(calendar, 'Tomorrow Show', stamp(27, 20));
      await calendar.pump(tester);

      expect(find.text('No releases today.'), findsOneWidget);
      expect(find.byType(NowLine), findsNothing);
      expect(find.byType(GuideRow), findsNothing);
      await tester.tap(_tonight);
      await tester.pumpAndSettle();
      expect(find.text('Nothing on tonight'), findsOneWidget);
      expect(find.text('No releases today.'), findsNothing);
      await calendar.stop(tester);
    });

    testWidgets('the services chosen in the filter apply to the guide', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      episode(calendar, 'Show evening', at(22));
      episode(calendar, 'Film evening', at(23), service: 'Films');
      await calendar.pump(tester);

      await tester.tap(find.widgetWithText(FilterChip, 'Shows'));
      await tester.pumpAndSettle();

      expect(titles(tester), ['Film evening']);
      expect(find.byType(NowLine), findsOneWidget);
      await tester.tap(find.widgetWithText(FilterChip, 'Films'));
      await tester.pumpAndSettle();
      expect(titles(tester), isEmpty);
      expect(find.byType(NowLine), findsNothing);
      await calendar.stop(tester);
    });
  });

  group('the rows keep their actions', () {
    testWidgets('a long press on an episode of the rail offers the search', (
      tester,
    ) async {
      final shows = SearchCommands();
      final calendar = await CalendarHarness.start(
        tester,
        now: at(21),
        names: const ['Shows'],
        commands: {'Shows': shows},
      );
      episode(calendar, 'Aired Show', at(7));
      await calendar.pump(tester);
      expect(find.byType(GuideRow), findsOneWidget);

      await tester.longPress(find.text('Aired Show'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(ListTile, 'Search'), findsOneWidget);
      expect(
        find.widgetWithText(ListTile, 'Interactive search'),
        findsOneWidget,
      );
      await calendar.stop(tester);
    });

    testWidgets('an episode of the rail can still be swiped to search', (
      tester,
    ) async {
      final shows = SearchCommands();
      final calendar = await CalendarHarness.start(
        tester,
        now: at(21),
        names: const ['Shows'],
        commands: {'Shows': shows},
      );
      episode(calendar, 'Aired Show', at(7));
      await calendar.pump(tester);

      expect(
        find.descendant(
          of: find.byType(GuideRow),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Dismissible &&
                w.key is ValueKey<(String, ItemRef, DateTime)>,
          ),
        ),
        findsOneWidget,
      );
      await calendar.stop(tester);
    });

    testWidgets('a tap on an episode of the rail opens it', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      calendar.server('Shows').hasDetails = true;
      episode(calendar, 'Later Show', at(22));
      await calendar.pump(tester);

      await tester.tap(find.text('Later Show'));
      await tester.pumpAndSettle();

      expect(find.textContaining('details of'), findsOneWidget);
      await calendar.stop(tester);
    });
  });

  group('the guide at large text', () {
    void content(CalendarHarness calendar) {
      episode(
        calendar,
        'An aired episode with a title long enough to wrap',
        at(20),
        slot: slotOf(hasFile: true),
      );
      episode(
        calendar,
        'The next episode with a title long enough to wrap',
        at(22, 45),
      );
      film(calendar, 'A film of today with a long name that wraps');
      episode(calendar, 'Tomorrow evening', stamp(27, 20));
    }

    for (final scale in [1.0, 1.3, 1.31, 1.5, 2.0, 2.5, 3.0]) {
      for (final mode in ['light', 'dark', 'true black']) {
        testWidgets('holds at $scale in $mode on 320 dp', (tester) async {
          if (mode != 'light') {
            tester.platformDispatcher.platformBrightnessTestValue =
                Brightness.dark;
            addTearDown(
              tester.platformDispatcher.clearPlatformBrightnessTestValue,
            );
          }
          final calendar = await CalendarHarness.start(
            tester,
            now: at(21),
            size: const Size(narrowWidth, 640),
          );
          content(calendar);
          await calendar.pump(
            tester,
            textScale: scale,
            trueBlack: mode == 'true black',
          );

          expect(tester.takeException(), isNull);
          expectTextFits(find.byType(RichText));
          await tester.drag(_agenda, const Offset(0, 4000));
          await tester.pumpAndSettle();
          expectTextFits(find.byType(RichText));
          expectChipLabelsFit(['Tonight', 'Films', 'Shows']);
          await tester.scrollUntilVisible(
            _rail('8:00 PM'),
            100,
            scrollable: find
                .descendant(of: _agenda, matching: find.byType(Scrollable))
                .first,
          );
          await tester.pumpAndSettle();
          expectTextFits(find.byType(RichText));
          final rail = tester.getRect(_rail('8:00 PM'));
          final tile = tester.getRect(
            find.descendant(
              of: find.ancestor(
                of: _rail('8:00 PM'),
                matching: find.byType(GuideRow),
              ),
              matching: find.byType(ListTile),
            ),
          );
          if (scale > 1.3) {
            expect(rail.bottom, lessThanOrEqualTo(tile.top + 1));
          } else {
            expect(rail.right, lessThanOrEqualTo(tile.left + 1));
          }
          expect(rail.left, greaterThanOrEqualTo(0));
          expect(rail.right, lessThanOrEqualTo(narrowWidth));
          await calendar.stop(tester);
        });
      }
    }

    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('is accessible at $scale', (tester) async {
        final calendar = await CalendarHarness.start(
          tester,
          now: at(21),
          size: const Size(narrowWidth, 640),
        );
        content(calendar);
        await calendar.pump(tester, textScale: scale);

        await expectAccessibleThroughout(tester);
        await calendar.stop(tester);
      });
    }
  });

  group('for a screen reader', () {
    testWidgets('reads what aired, then Now, then what is next', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(tester, now: at(21, 5));
      film(calendar, 'Film of today');
      episode(calendar, 'Later Show', at(22));
      episode(calendar, 'Aired Show', at(20));
      await calendar.pump(tester);

      final order = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ];
      int at0(Pattern label) => order.indexWhere(
        (text) => label is RegExp ? label.hasMatch(text) : text == label,
      );
      final allDay = at0('All day');
      final film0 = at0(RegExp('Film of today'));
      final aired = at0(RegExp('Aired Show'));
      final now = at0('Now, 9:05 PM');
      final later = at0(RegExp('Later Show'));

      expect(
        [allDay, film0, aired, now, later].every((index) => index >= 0),
        isTrue,
        reason: '$order',
      );
      expect(allDay, lessThan(film0));
      expect(film0, lessThan(aired));
      expect(aired, lessThan(now));
      expect(now, lessThan(later));
      semantics.dispose();
      await calendar.stop(tester);
    });

    testWidgets('names the Tonight chip and whether it is chosen', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(tester, now: at(21));
      await calendar.pump(tester);

      expect(
        tester.getSemantics(_tonight),
        isSemantics(label: 'Tonight', isSelected: false),
      );
      await tester.tap(_tonight);
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(_tonight),
        isSemantics(label: 'Tonight', isSelected: true),
      );
      semantics.dispose();
      await calendar.stop(tester);
    });
  });
}
