library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/empty_state_checks.dart'
    hide buttonLabelled, expectButtonAtLeast48;
import 'package:ui/testing/text_fits.dart';

import '../library/empty_support.dart'
    show
        buttonLabelled,
        expectButtonAtLeast48,
        expectButtonsAboveWords,
        expectButtonsBelowWords;
import 'support.dart';

final _noon = DateTime(2026, 11, 26, 12);

const _words = 'Nothing is coming in the following 29 days.';
const _discover = 'Discover movies';
const _show = 'Include releases not in my library';

Future<CalendarHarness> _start(
  WidgetTester tester, {
  bool withSeerr = true,
  bool on = false,
  Size size = const Size(400, 900),
  List<String> names = const ['Films'],
}) async {
  final calendar = await CalendarHarness.start(
    tester,
    now: _noon,
    names: names,
    withSeerr: withSeerr,
    size: size,
  );
  if (on) {
    final profile = await calendar.app.activeProfile;
    await calendar.app.services.preferences.saveCalendarOptions(
      profile,
      const CalendarOptions(showNotInLibrary: true),
    );
  }
  return calendar;
}

Future<void> _finish(WidgetTester tester, CalendarHarness calendar) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await calendar.stop(tester);
}

void main() {
  testWidgets('an empty range says so and offers both next steps', (
    tester,
  ) async {
    final calendar = await _start(tester);
    await calendar.pump(tester);

    expect(find.text(_words), findsOneWidget);
    expect(find.byIcon(Icons.calendar_month_outlined), findsWidgets);
    expect(find.text('No releases today.'), findsOneWidget);
    expect(buttonLabelled(_show), findsOneWidget);
    expect(buttonLabelled(_discover), findsOneWidget);
    expect(tester.widget(buttonLabelled(_show)), isA<FilledButton>());
    expectButtonAtLeast48(tester, _show);
    expectButtonAtLeast48(tester, _discover);
    expectButtonsBelowWords(tester, _words, [_show, _discover]);
    expectColourNotAlone(tester);
    await _finish(tester, calendar);
  });

  testWidgets('with the releases on, the range offers only Discover', (
    tester,
  ) async {
    final calendar = await _start(tester, on: true);
    await calendar.pump(tester);

    expect(find.text(_words), findsOneWidget);
    expect(buttonLabelled(_show), findsNothing);
    expect(buttonLabelled(_discover), findsOneWidget);
    await _finish(tester, calendar);
  });

  testWidgets('without a Seerr nothing is offered', (tester) async {
    final calendar = await _start(tester, withSeerr: false);
    await calendar.pump(tester);

    expect(find.text(_words), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(OutlinedButton), findsOneWidget);
    expect(find.text('Show later days'), findsOneWidget);
    await _finish(tester, calendar);
  });

  testWidgets('Show releases turns the option on and the button goes', (
    tester,
  ) async {
    final calendar = await _start(tester);
    await calendar.pump(tester);

    await tester.tap(buttonLabelled(_show));
    await tester.pumpAndSettle();

    final profile = await calendar.app.activeProfile;
    expect(
      (await calendar.app.services.preferences.calendarOptions(profile))
          .showNotInLibrary,
      isTrue,
    );
    expect(buttonLabelled(_show), findsNothing);
    expect(find.text(_words), findsOneWidget);
    await _finish(tester, calendar);
  });

  testWidgets('Discover opens the discovery of the first service', (
    tester,
  ) async {
    final calendar = await _start(tester);
    await calendar.pump(tester);

    await tester.tap(buttonLabelled(_discover));
    await tester.pumpAndSettle();

    expect(find.text('discover ${calendar.ids['Films']}'), findsOneWidget);
    await _finish(tester, calendar);
  });

  testWidgets('a release in the range shows no empty state', (tester) async {
    final calendar = await _start(tester);
    calendar.release('Films', 'Next week', DateTime(2026, 12, 3));
    await calendar.pump(tester);

    expect(find.text(_words), findsNothing);
    expect(buttonLabelled(_show), findsNothing);
    expect(buttonLabelled(_discover), findsNothing);
    await _finish(tester, calendar);
  });

  testWidgets('a title not in the library fills the range when shown', (
    tester,
  ) async {
    final calendar = await _start(tester, on: true);
    calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
    await calendar.pump(tester);

    expect(find.text('Far Film'), findsOneWidget);
    expect(find.text(_words), findsNothing);
    expect(buttonLabelled(_discover), findsNothing);
    await _finish(tester, calendar);
  });

  testWidgets('a service that did not answer is no empty state', (
    tester,
  ) async {
    final calendar = await _start(tester, names: ['Films', 'Shows']);
    calendar.server('Films').failure = const Unreachable();
    await calendar.pump(tester);

    expect(find.text(_words), findsNothing);
    expect(buttonLabelled(_show), findsNothing);
    expect(buttonLabelled(_discover), findsNothing);
    expect(
      find.text('No releases from the services that answered.'),
      findsOneWidget,
    );
    expect(find.textContaining('did not answer'), findsOneWidget);
    await _finish(tester, calendar);
  });

  testWidgets('a service that is still reading is no empty state', (
    tester,
  ) async {
    final calendar = await _start(tester);
    final held = Completer<void>();
    calendar.server('Films').held = held;
    await calendar.pump(tester, settle: false);

    expect(find.text(_words), findsNothing);
    expect(buttonLabelled(_show), findsNothing);
    expect(buttonLabelled(_discover), findsNothing);
    held.complete();
    await tester.pumpAndSettle();
    expect(find.text(_words), findsOneWidget);
    await _finish(tester, calendar);
  });

  testWidgets('a range being read again is not called empty yet', (
    tester,
  ) async {
    final calendar = await _start(tester);
    await calendar.pump(tester);
    expect(find.text(_words), findsOneWidget);

    final held = Completer<void>();
    calendar.server('Films').held = held;
    await tester.fling(find.byType(ListView).first, const Offset(0, 400), 1000);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(LinearProgressIndicator), findsWidgets);
    expect(find.text(_words), findsNothing);
    expect(buttonLabelled(_show), findsNothing);
    held.complete();
    await tester.pumpAndSettle();
    expect(find.text(_words), findsOneWidget);
    await _finish(tester, calendar);
  });

  testWidgets('the buttons come before the words above 1.0 text', (
    tester,
  ) async {
    final calendar = await _start(tester, size: const Size(400, 1600));
    await calendar.pump(tester, textScale: 1.05);

    expectButtonsAboveWords(tester, _words, [_show, _discover]);
    await _finish(tester, calendar);
  });

  group('at 320 dp', () {
    for (final scale in emptyTextScales) {
      testWidgets('fits at $scale times text in every theme', (tester) async {
        final semantics = tester.ensureSemantics();
        final calendar = await _start(
          tester,
          size: const Size(narrowWidth, 640),
        );
        await calendar.pump(tester, textScale: scale);

        final list = find
            .byWidgetPredicate(
              (widget) => widget is Scrollable && widget.axis == Axis.vertical,
            )
            .first;
        await tester.scrollUntilVisible(
          find.text(_words),
          100,
          scrollable: list,
        );
        await tester.pumpAndSettle();
        expectTextFits(find.text(_words));
        for (final label in [_show, _discover]) {
          await tester.scrollUntilVisible(
            buttonLabelled(label),
            100,
            scrollable: list,
          );
          await tester.ensureVisible(buttonLabelled(label));
          await tester.pumpAndSettle();
          expectButtonOnScreen(tester, label, const Size(narrowWidth, 640));
          expectButtonAtLeast48(tester, label);
          expectTextFits(find.text(label));
        }
        await expectAccessible(tester);
        semantics.dispose();
        await _finish(tester, calendar);
      });
    }
  });
}
