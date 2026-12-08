library;

import 'package:arr_client/features/artwork/row_thumbnail.dart';
import 'package:arr_client/features/calendar/calendar_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import 'support.dart';

final _noon = DateTime(2026, 11, 26, 12);

final _cover = [
  MediaImage(
    type: MediaImageType.cover,
    remoteUrl: Uri.parse('https://images.invalid/cover.jpg'),
  ),
];

Finder _row(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(ListTile));

Finder _coverIn(String title) =>
    find.descendant(of: _row(title), matching: find.byType(CoverThumbnail));

Finder _posterIn(String title) =>
    find.descendant(of: _row(title), matching: find.byType(PosterThumbnail));

Finder _iconIn(String title) => find.descendant(
  of: _row(title),
  matching: find.byIcon(Icons.album_outlined),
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
  group('an album of the agenda', () {
    testWidgets('shows its cover, square, with the state badge', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: _noon);
      calendar.release(
        'Films',
        'Artist - Album',
        DateTime(2026, 11, 26),
        mediaKind: MediaKind.album,
        kind: CalendarDateKind.releaseDate,
        images: _cover,
      );
      await calendar.pump(tester);

      expect(_coverIn('Artist - Album'), findsOneWidget);
      expect(_posterIn('Artist - Album'), findsNothing);
      final size = tester.getSize(_coverIn('Artist - Album'));
      expect(size.width, size.height);
      expect(
        find.descendant(
          of: _row('Artist - Album'),
          matching: find.byIcon(Icons.error_outline),
        ),
        findsOneWidget,
      );
      await _finish(tester, calendar);
    });

    testWidgets('keeps the icon when it has no image', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: _noon);
      calendar.release(
        'Films',
        'Artist - Album',
        DateTime(2026, 11, 26),
        mediaKind: MediaKind.album,
        kind: CalendarDateKind.releaseDate,
      );
      await calendar.pump(tester);

      expect(_coverIn('Artist - Album'), findsNothing);
      expect(_iconIn('Artist - Album'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('fits 320 dp at 200% text, with and without a cover', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(
        tester,
        now: _noon,
        size: const Size(320, 640),
      );
      calendar
        ..release(
          'Films',
          'Four Long Name Bands - Large Album With Long Title Parts',
          DateTime(2026, 11, 26),
          mediaKind: MediaKind.album,
          kind: CalendarDateKind.releaseDate,
          images: _cover,
        )
        ..release(
          'Films',
          'Another artist - An album without artwork',
          DateTime(2026, 11, 26),
          id: 2,
          mediaKind: MediaKind.album,
          kind: CalendarDateKind.releaseDate,
        );
      await calendar.pump(tester, textScale: 2);

      expect(tester.takeException(), isNull);
      expectTextFits(
        find.textContaining('Four Long Name Bands', skipOffstage: false),
      );
      await expectAccessibleThroughout(tester);
      semantics.dispose();
      await _finish(tester, calendar);
    });
  });

  group('a long album title wraps in the week view and the month sheet', () {
    void seed(CalendarHarness calendar) => calendar.release(
      'Films',
      'Four Long Name Bands - Large Album With Long Title Parts',
      DateTime(2026, 11, 26),
      mediaKind: MediaKind.album,
      kind: CalendarDateKind.releaseDate,
      images: _cover,
    );

    testWidgets('week', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(
        tester,
        now: _noon,
        size: const Size(320, 640),
      );
      seed(calendar);
      await calendar.pump(tester, tab: CalendarTab.week, textScale: 2);

      expect(tester.takeException(), isNull);
      expectTextFits(
        find.textContaining('Four Long Name Bands', skipOffstage: false),
      );
      await expectAccessibleThroughout(tester);
      semantics.dispose();
      await _finish(tester, calendar);
    });

    testWidgets('month list of the selected day', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(
        tester,
        now: _noon,
        size: const Size(320, 640),
      );
      seed(calendar);
      await calendar.pump(tester, tab: CalendarTab.month, textScale: 2);

      expect(tester.takeException(), isNull);
      expectTextFits(
        find.textContaining('Four Long Name Bands', skipOffstage: false),
      );
      await expectAccessibleThroughout(tester);
      semantics.dispose();
      await _finish(tester, calendar);
    });
  });

  group('a book', () {
    for (final imported in [false, true]) {
      final what = imported ? 'imported today' : 'of the agenda';
      testWidgets('$what shows its cover with the state badge and fits 320 dp '
          'at 200% text', (tester) async {
        final semantics = tester.ensureSemantics();
        final calendar = await CalendarHarness.start(
          tester,
          now: _noon,
          size: const Size(320, 640),
        );
        const name = 'An Author - A Large Book With Long Title Parts';
        if (imported) {
          calendar.imported(
            'Films',
            name,
            DateTime(2026, 11, 26, 9, 15),
            mediaKind: MediaKind.book,
            images: _cover,
          );
        } else {
          calendar.release(
            'Films',
            name,
            DateTime(2026, 11, 26),
            mediaKind: MediaKind.book,
            kind: CalendarDateKind.releaseDate,
            images: _cover,
          );
        }
        await calendar.pump(
          tester,
          tab: imported ? CalendarTab.downloaded : CalendarTab.agenda,
          textScale: 2,
        );

        expect(_posterIn(name), findsOneWidget);
        expect(_coverIn(name), findsNothing);
        expect(
          find.descendant(of: _row(name), matching: find.byType(StateBadge)),
          findsOneWidget,
        );
        expectTextFits(find.textContaining('An Author', skipOffstage: false));
        await expectAccessibleThroughout(tester);
        semantics.dispose();
        await _finish(tester, calendar);
      });
    }
  });

  group('an album imported today', () {
    testWidgets('shows its cover, square, when it has one', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: _noon);
      calendar.imported(
        'Films',
        'Artist - Album',
        DateTime(2026, 11, 26, 9, 15),
        mediaKind: MediaKind.album,
        images: _cover,
      );
      await calendar.pump(tester, tab: CalendarTab.downloaded);

      expect(_coverIn('Artist - Album'), findsOneWidget);
      expect(_posterIn('Artist - Album'), findsNothing);
      final size = tester.getSize(_coverIn('Artist - Album'));
      expect(size.width, size.height);
      await _finish(tester, calendar);
    });

    testWidgets('keeps the icon when it has no image', (tester) async {
      final calendar = await CalendarHarness.start(tester, now: _noon);
      calendar.imported(
        'Films',
        'Artist - Album',
        DateTime(2026, 11, 26, 9, 15),
        mediaKind: MediaKind.album,
      );
      await calendar.pump(tester, tab: CalendarTab.downloaded);

      expect(_coverIn('Artist - Album'), findsNothing);
      expect(_iconIn('Artist - Album'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('fits 320 dp at 200% text, with and without a cover', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(
        tester,
        now: _noon,
        size: const Size(320, 640),
      );
      calendar
        ..imported(
          'Films',
          'Four Long Name Bands - Large Album With Long Title Parts',
          DateTime(2026, 11, 26, 9, 15),
          id: 3,
          mediaKind: MediaKind.album,
          images: _cover,
        )
        ..imported(
          'Films',
          'Imported without artwork',
          DateTime(2026, 11, 26, 8),
          mediaKind: MediaKind.album,
        );
      await calendar.pump(tester, tab: CalendarTab.downloaded, textScale: 2);

      expect(tester.takeException(), isNull);
      expectTextFits(
        find.textContaining('Four Long Name Bands', skipOffstage: false),
      );
      await expectAccessibleThroughout(tester);
      semantics.dispose();
      await _finish(tester, calendar);
    });
  });
}
