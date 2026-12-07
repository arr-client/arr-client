library;

import 'package:arr_client/features/artwork/row_thumbnail.dart';
import 'package:arr_client/features/calendar/calendar_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'support.dart';

final _noon = DateTime(2026, 11, 26, 12);

final _poster = [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/alien.jpg'),
  ),
];

Finder _row(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(ListTile));

Finder _posterIn(String title) =>
    find.descendant(of: _row(title), matching: find.byType(PosterThumbnail));

Finder _iconIn(String title) => find.descendant(
  of: _row(title),
  matching: find.byIcon(Icons.movie_outlined),
);

Future<void> _finish(WidgetTester tester, CalendarHarness calendar) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await calendar.stop(tester);
}

void main() {
  group('a movie of the agenda', () {
    testWidgets('shows its poster with the state badge when it has one', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: _noon);
      calendar.release(
        'Films',
        'Alien',
        DateTime(2026, 11, 26),
        images: _poster,
      );
      await calendar.pump(tester);

      expect(_posterIn('Alien'), findsOneWidget);
      expect(
        find.descendant(
          of: _row('Alien'),
          matching: find.byIcon(Icons.error_outline),
        ),
        findsOneWidget,
      );
      await _finish(tester, calendar);
    });

    testWidgets('keeps the icon when it has no image', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: _noon);
      calendar.release('Films', 'Alien', DateTime(2026, 11, 26));
      await calendar.pump(tester);

      expect(_posterIn('Alien'), findsNothing);
      expect(_iconIn('Alien'), findsOneWidget);
      await _finish(tester, calendar);
    });

    for (final trueBlack in [false, true]) {
      testWidgets('with and without a poster fits 320 dp at 200% text'
          '${trueBlack ? ' in true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final calendar = await CalendarHarness.start(
          tester,
          now: _noon,
          size: const Size(320, 640),
        );
        calendar
          ..release(
            'Films',
            'A very long film title that has to wrap onto several lines',
            DateTime(2026, 11, 26),
            images: _poster,
          )
          ..release(
            'Films',
            'Another film without any artwork at all',
            DateTime(2026, 11, 26),
            id: 2,
          );
        await calendar.pump(tester, textScale: 2, trueBlack: trueBlack);

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester);
        semantics.dispose();
        await _finish(tester, calendar);
      });
    }
  });

  group('a movie imported today', () {
    testWidgets('shows its poster when it has one', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: _noon);
      calendar.imported(
        'Films',
        'Alien',
        DateTime(2026, 11, 26, 9, 15),
        images: _poster,
      );
      await calendar.pump(tester, tab: CalendarTab.downloaded);

      expect(_posterIn('Alien'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('keeps the icon when it has no image', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: _noon);
      calendar.imported('Films', 'Alien', DateTime(2026, 11, 26, 9, 15));
      await calendar.pump(tester, tab: CalendarTab.downloaded);

      expect(_posterIn('Alien'), findsNothing);
      expect(_iconIn('Alien'), findsOneWidget);
      await _finish(tester, calendar);
    });

    for (final trueBlack in [false, true]) {
      testWidgets('with and without a poster fits 320 dp at 200% text'
          '${trueBlack ? ' in true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final calendar = await CalendarHarness.start(
          tester,
          now: _noon,
          size: const Size(320, 640),
        );
        calendar
          ..imported(
            'Films',
            'A very long imported film title that has to wrap',
            DateTime(2026, 11, 26, 9, 15),
            id: 3,
            images: _poster,
          )
          ..imported(
            'Films',
            'Imported without artwork',
            DateTime(2026, 11, 26, 8),
          );
        await calendar.pump(
          tester,
          tab: CalendarTab.downloaded,
          textScale: 2,
          trueBlack: trueBlack,
        );

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester);
        semantics.dispose();
        await _finish(tester, calendar);
      });
    }
  });
}
