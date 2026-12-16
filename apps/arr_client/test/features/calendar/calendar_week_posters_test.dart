library;

import 'package:arr_client/features/calendar/calendar_screen.dart';
import 'package:arr_client/features/calendar/week_grid.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import 'support.dart';

final _noon = DateTime(2026, 11, 26, 12);

List<MediaImage> _poster(String name) => [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

Finder _posterOf(String name) => find.byWidgetPredicate(
  (widget) => widget is GuidePoster && widget.row.name == name,
);

String _urlOf(WidgetTester tester, String name) => tester
    .widget<GuidePoster>(_posterOf(name))
    .row
    .images
    .single
    .remoteUrl
    .toString();

Future<void> _finish(WidgetTester tester, CalendarHarness calendar) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await calendar.stop(tester);
}

void main() {
  group('the week guide row header', () {
    testWidgets('carries the poster of its own row', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: _noon);
      calendar
        ..release(
          'Films',
          'Alien',
          DateTime(2026, 11, 26),
          images: _poster('alien'),
        )
        ..release(
          'Films',
          'Brazil',
          DateTime(2026, 11, 26),
          id: 2,
          images: _poster('brazil'),
        );
      await calendar.pump(tester, tab: CalendarTab.week);

      expect(_posterOf('Alien'), findsOneWidget);
      expect(_posterOf('Brazil'), findsOneWidget);
      expect(_urlOf(tester, 'Alien'), 'https://images.invalid/alien.jpg');
      expect(_urlOf(tester, 'Brazil'), 'https://images.invalid/brazil.jpg');
      await _finish(tester, calendar);
    });

    testWidgets('shows initials when the row has no picture', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: _noon);
      calendar.release('Films', 'Alien Nation', DateTime(2026, 11, 26));
      await calendar.pump(tester, tab: CalendarTab.week);

      expect(
        find.descendant(
          of: _posterOf('Alien Nation'),
          matching: find.byType(ArtworkPlaceholder),
        ),
        findsOneWidget,
      );
      await _finish(tester, calendar);
    });

    testWidgets('keeps the name as text and the poster out of the spoken '
        'tree', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(tester, now: _noon);
      calendar.release(
        'Films',
        'Alien',
        DateTime(2026, 11, 26),
        images: _poster('alien'),
      );
      await calendar.pump(tester, tab: CalendarTab.week);

      expect(find.text('Alien'), findsWidgets);
      expect(
        find.ancestor(
          of: _posterOf('Alien'),
          matching: find.byType(ExcludeSemantics),
        ),
        findsWidgets,
      );
      semantics.dispose();
      await _finish(tester, calendar);
    });

    for (final theme in ['light and dark', 'true black']) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets('fits 320 dp at ${scale * 100}% text in $theme', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          final calendar = await CalendarHarness.start(
            tester,
            now: _noon,
            size: const Size(320, 640),
          );
          final day = DateTime(2026, 11, 26);
          calendar
            ..release(
              'Films',
              'A very long film title that has to wrap onto several lines',
              day,
              images: _poster('long'),
            )
            ..release('Films', 'Another film without artwork', day, id: 2);
          await calendar.pump(
            tester,
            tab: CalendarTab.week,
            textScale: scale,
            trueBlack: theme == 'true black',
          );

          expect(tester.takeException(), isNull);
          final title = find.textContaining('A very long film');
          for (var i = 0; i < 10 && title.evaluate().isEmpty; i++) {
            await tester.drag(
              find.byType(ListView).first,
              const Offset(0, -200),
            );
            await tester.pumpAndSettle();
          }
          expectTextFits(title);
          await expectAccessibleThroughout(tester);
          semantics.dispose();
          await _finish(tester, calendar);
        });
      }
    }

    testWidgets('builds only the posters of the rows on screen', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(
        tester,
        now: _noon,
        size: const Size(400, 640),
      );
      for (var i = 0; i < 40; i++) {
        calendar.release(
          'Films',
          'Film ${i.toString().padLeft(2, '0')}',
          DateTime(2026, 11, 26),
          id: i + 1,
          images: _poster('f$i'),
        );
      }
      await calendar.pump(tester, tab: CalendarTab.week);

      expect(find.byType(GuidePoster).evaluate().length, lessThan(40));
      await _finish(tester, calendar);
    });
  });
}
