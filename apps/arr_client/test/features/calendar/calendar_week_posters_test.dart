library;

import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/calendar_screen.dart';
import 'package:arr_client/features/calendar/week_grid.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

ArtworkLoader _loader(WidgetTester tester, CalendarHarness calendar) {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(GuidePoster).first),
  );
  final id = calendar.ids['Films']!;
  return container.read(scopeProvider)!.instance(id)!.context.artwork;
}

ImageProvider<Object> _providerOf(WidgetTester tester, String name) => tester
    .widget<Image>(
      find.descendant(of: _posterOf(name), matching: find.byType(Image)),
    )
    .image;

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

    for (final theme in ['light', 'dark', 'true black']) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets('fits 320 dp at ${scale * 100}% text in $theme', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          tester.platformDispatcher.platformBrightnessTestValue =
              theme == 'light' ? Brightness.light : Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          final calendar = await CalendarHarness.start(
            tester,
            now: _noon,
            size: const Size(320, 640),
          );
          final day = DateTime(2026, 11, 26);
          const long =
              'A very long film title that has to wrap onto several lines';
          calendar
            ..release('Films', long, day, images: _poster('long'))
            ..release('Films', 'Another film without artwork', day, id: 2);
          await calendar.pump(
            tester,
            tab: CalendarTab.week,
            textScale: scale,
            trueBlack: theme == 'true black',
          );

          final title = find.textContaining('A very long film');
          for (var i = 0; i < 10 && title.evaluate().isEmpty; i++) {
            await tester.drag(
              find.byType(ListView).first,
              const Offset(0, -200),
            );
            await tester.pumpAndSettle();
          }
          expect(tester.takeException(), isNull);
          expect(
            Theme.of(tester.element(_posterOf(long))).brightness,
            theme == 'light' ? Brightness.light : Brightness.dark,
          );
          final header = [
            for (final box
                in find
                    .ancestor(
                      of: _posterOf(long),
                      matching: find.byType(Container),
                    )
                    .evaluate())
              tester.getRect(find.byWidget(box.widget)),
          ].reduce((a, b) => a.width <= b.width ? a : b);
          final poster = tester.getRect(_posterOf(long));
          final name = tester.getRect(title.first);
          expect(poster.width, GuidePoster.width);
          expect(GuidePoster.width, lessThanOrEqualTo(header.width - 16));
          expect(poster.left, greaterThanOrEqualTo(header.left));
          expect(poster.right, lessThanOrEqualTo(header.right - 8));
          expect(poster.bottom, lessThanOrEqualTo(name.top));
          expect(name.right, lessThanOrEqualTo(header.right));
          expectTextFits(title);
          await expectAccessibleThroughout(tester);
          semantics.dispose();
          await _finish(tester, calendar);
        });
      }
    }

    testWidgets('asks the artwork loader for the image of its own row', (
      tester,
    ) async {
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

      final loader = _loader(tester, calendar);
      ImageProvider<Object> expected(String name) => ResizeImage(
        loader.image(_poster(name).single)!,
        width: 64,
        policy: ResizeImagePolicy.fit,
      );
      expect(_providerOf(tester, 'Alien'), expected('alien'));
      expect(_providerOf(tester, 'Brazil'), expected('brazil'));
      expect(_providerOf(tester, 'Alien'), isNot(expected('brazil')));
      await _finish(tester, calendar);
    });

    testWidgets('shows only the placeholder when third-party artwork is off', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: _noon);
      await calendar.app.services.preferences.setLoadThirdPartyArtwork(false);
      calendar.release(
        'Films',
        'Alien',
        DateTime(2026, 11, 26),
        images: _poster('alien'),
      );
      await calendar.pump(tester, tab: CalendarTab.week);

      expect(
        find.descendant(of: _posterOf('Alien'), matching: find.byType(Image)),
        findsNothing,
      );
      expect(
        find.descendant(
          of: _posterOf('Alien'),
          matching: find.byType(ArtworkPlaceholder),
        ),
        findsOneWidget,
      );
      await _finish(tester, calendar);
    });

    testWidgets('takes the first event of the row that has a poster', (
      tester,
    ) async {
      final calendar = await CalendarHarness.start(tester, now: _noon);
      calendar
        ..release(
          'Films',
          'Alien',
          DateTime(2026, 11, 26),
          group: 'Alien',
          images: [
            MediaImage(
              type: MediaImageType.fanart,
              remoteUrl: Uri.parse('https://images.invalid/fan.jpg'),
            ),
          ],
        )
        ..release(
          'Films',
          'Alien 2',
          DateTime(2026, 11, 27),
          group: 'Alien',
          images: _poster('later'),
        );
      await calendar.pump(tester, tab: CalendarTab.week);

      expect(_urlOf(tester, 'Alien'), 'https://images.invalid/later.jpg');
      await _finish(tester, calendar);
    });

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
