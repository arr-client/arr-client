@TestOn('linux || mac-os')
library;

import 'dart:async';

import 'package:arr_client/features/calendar/guide_rows.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import 'calendar_guide_test.dart' show at, crowd, episode, film, inView, stamp;
import 'calendar_status_test.dart' show slotOf;
import 'support.dart';

Finder get _agenda => find.byType(ListView).first;

Finder get _tonight => find.widgetWithText(ChoiceChip, 'Tonight');

Finder get _show => find.widgetWithText(OutlinedButton, 'Show Fri, Nov 27');

Finder get _note => find.text('Nothing on tonight');

double _offset(WidgetTester tester) => tester
    .state<ScrollableState>(find.byType(Scrollable).at(1))
    .position
    .pixels;

Finder _railBox(String time) => find
    .ancestor(
      of: find.descendant(of: find.byType(GuideRow), matching: find.text(time)),
      matching: find.byType(DecoratedBox),
    )
    .first;

void _seedNothingTonight(CalendarHarness calendar) {
  episode(calendar, 'Morning Show', at(9));
  episode(calendar, 'Next evening', stamp(27, 20));
}

Future<void> _tapTonight(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.drag(_agenda, const Offset(0, 4000));
    await tester.pumpAndSettle();
  }
  await tester.tap(_tonight);
  await tester.pumpAndSettle();
}

void main() {
  group('the All day heading', () {
    testWidgets('is a heading for a screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(tester, now: at(21));
      episode(calendar, 'Later Show', at(22));
      film(calendar, 'Film of today');
      await calendar.pump(tester);

      expect(
        tester.getSemantics(find.text('All day')),
        isSemantics(label: 'All day', isHeader: true),
      );
      semantics.dispose();
      await calendar.stop(tester);
    });
  });

  group('the style of the time rail', () {
    testWidgets('an aired rail is quiet and a coming one is accented', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: at(21));
      episode(calendar, 'Aired Show', at(20), slot: slotOf(hasFile: true));
      episode(calendar, 'Later Show', at(22));
      await calendar.pump(tester);
      final colours = ItemStateColors.ofContext(
        tester.element(find.byType(GuideRow).first),
      );

      final aired = tester.widget<DecoratedBox>(_railBox('8:00 PM'));
      final airedBorder = (aired.decoration as BoxDecoration).border! as Border;
      expect(airedBorder.top.color, colours.downloaded.container);
      final airedText = tester.widget<Text>(
        find.descendant(
          of: find.byType(GuideRow),
          matching: find.text('8:00 PM'),
        ),
      );
      expect(airedText.style!.fontWeight, FontWeight.normal);

      final coming = tester.widget<DecoratedBox>(_railBox('10:00 PM'));
      final comingBorder =
          (coming.decoration as BoxDecoration).border! as Border;
      expect(comingBorder.top.color, colours.unreleased.accent);
      final comingText = tester.widget<Text>(
        find.descendant(
          of: find.byType(GuideRow),
          matching: find.text('10:00 PM'),
        ),
      );
      expect(comingText.style!.fontWeight, FontWeight.bold);
      await calendar.stop(tester);
    });
  });

  group('before the first complete answer', () {
    testWidgets('a Tonight tap lets the answer scroll once it arrives', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(23, 45),
        size: const Size(400, 400),
      );
      for (var i = 0; i < 30; i++) {
        film(calendar, 'Film $i');
      }
      crowd(calendar, evening: 18);
      final held = Completer<void>();
      calendar.server('Shows').held = held;
      await calendar.pump(tester, settle: false);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.drag(_agenda, const Offset(0, -300));
      await tester.pump(const Duration(seconds: 1));
      expect(_offset(tester), greaterThan(0));

      await tester.tap(_tonight);
      await tester.pump(const Duration(milliseconds: 50));
      held.complete();
      await tester.pumpAndSettle();

      expect(inView(tester, find.text('Next Show')), isTrue);
      await calendar.stop(tester);
    });

    testWidgets('a filter change lets the answer scroll once it arrives', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(23, 45),
        size: const Size(400, 400),
      );
      for (var i = 0; i < 30; i++) {
        film(calendar, 'Film $i');
      }
      crowd(calendar);
      final held = Completer<void>();
      calendar.server('Shows').held = held;
      await calendar.pump(tester, settle: false);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.drag(_agenda, const Offset(0, -300));
      await tester.pump(const Duration(seconds: 1));
      expect(_offset(tester), greaterThan(0));

      await tester.tap(find.widgetWithText(FilterChip, 'Films'));
      await tester.pump(const Duration(milliseconds: 50));
      held.complete();
      await tester.pumpAndSettle();

      expect(inView(tester, find.text('Next Show')), isTrue);
      await calendar.stop(tester);
    });
  });

  group('Nothing on tonight', () {
    testWidgets('offers a day that holds only a title not in the library', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(12),
        names: const ['Shows'],
        withSeerr: true,
        size: const Size(400, 600),
      );
      final profile = await calendar.app.activeProfile;
      await calendar.app.services.preferences.saveCalendarOptions(
        profile,
        const CalendarOptions(showNotInLibrary: true),
      );
      calendar.seerr!.movies([upcoming(7, 'Far Film', stamp(28, 0))]);
      episode(calendar, 'Morning Show', at(9));
      await calendar.pump(tester);

      await tester.tap(_tonight);
      await tester.pumpAndSettle();
      final offer = find.widgetWithText(OutlinedButton, 'Show Sat, Nov 28');
      expect(offer, findsOneWidget);
      await tester.tap(offer);
      await tester.pumpAndSettle();

      expect(_note, findsNothing);
      expect(find.text('Far Film'), findsOneWidget);
      expect(tester.widget<ChoiceChip>(_tonight).selected, isFalse);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 11));
      await calendar.stop(tester);
    });

    for (final scale in [1.0, 1.3, 1.31, 1.5, 2.0, 2.5, 3.0]) {
      for (final mode in ['light', 'dark', 'true black']) {
        testWidgets('is whole and in view at $scale in $mode on 320 dp', (
          tester,
        ) async {
          if (mode != 'light') {
            tester.platformDispatcher.platformBrightnessTestValue =
                Brightness.dark;
            addTearDown(
              tester.platformDispatcher.clearPlatformBrightnessTestValue,
            );
          }
          final calendar = await CalendarHarness.start(
            tester,
            now: at(12),
            size: const Size(narrowWidth, 640),
          );
          _seedNothingTonight(calendar);
          await calendar.pump(
            tester,
            textScale: scale,
            trueBlack: mode == 'true black',
          );

          await _tapTonight(tester);

          expect(tester.takeException(), isNull);
          expect(_note, findsOneWidget);
          expect(_show, findsOneWidget);
          expectTextFits(find.byType(RichText));
          final where =
              'list ${tester.getRect(_agenda)} note ${tester.getRect(_note)} '
              'show ${tester.getRect(_show)}';
          expect(inView(tester, _note), isTrue, reason: where);
          expect(inView(tester, _show), isTrue, reason: where);
          await calendar.stop(tester);
        });
      }
    }

    testWidgets('reads the full date on the Show button', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(tester, now: at(12));
      _seedNothingTonight(calendar);
      await calendar.pump(tester);
      await _tapTonight(tester);

      expect(_show, findsOneWidget);
      expect(
        find.bySemanticsLabel('Show Friday, November 27, 2026'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Show Fri, Nov 27'), findsNothing);
      semantics.dispose();
      await calendar.stop(tester);
    });

    testWidgets('keeps the Tonight chip and the Show button 48 dp', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: at(12));
      _seedNothingTonight(calendar);
      await calendar.pump(tester);
      await _tapTonight(tester);

      for (final control in [_tonight, _show]) {
        final size = tester.getSize(control);
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }
      await calendar.stop(tester);
    });

    testWidgets('is accessible at 3.0 on 320 dp', (tester) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: at(12),
        size: const Size(narrowWidth, 640),
      );
      _seedNothingTonight(calendar);
      await calendar.pump(tester, textScale: 3);
      await _tapTonight(tester);

      await expectAccessibleThroughout(tester);
      await calendar.stop(tester);
    });
  });
}
