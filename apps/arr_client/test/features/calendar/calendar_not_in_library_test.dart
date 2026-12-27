library;

import 'dart:async';

import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/artwork/row_thumbnail.dart';
import 'package:arr_client/features/calendar/calendar_screen.dart';
import 'package:arr_client/features/calendar/month_grid.dart';
import 'package:arr_client/features/calendar/not_in_library_data.dart';
import 'package:arr_client/features/calendar/not_in_library_tiles.dart';
import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import 'support.dart';

final _noon = DateTime(2026, 11, 26, 12);
final _today = DateTime(2026, 11, 26);

Future<CalendarHarness> _start(
  WidgetTester tester, {
  bool on = true,
  bool withSeerr = true,
  bool requests = true,
  Size size = const Size(400, 800),
}) async {
  final calendar = await CalendarHarness.start(
    tester,
    now: _noon,
    withSeerr: withSeerr,
    seerrRequests: requests,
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

Future<void> _options(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Calendar options'));
  await tester.pumpAndSettle();
}

Future<void> _done(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Done'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Done'));
  await tester.pumpAndSettle();
}

Future<void> _pull(WidgetTester tester) async {
  await tester.fling(find.byType(ListView).first, const Offset(0, 400), 1000);
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Finder _tile(String title) => find.ancestor(
  of: find.text(title),
  matching: find.byType(NotInLibraryTile),
);

Finder _cell(String title) => find.ancestor(
  of: find.text(title),
  matching: find.byType(NotInLibraryCell),
);

ImageProvider<Object> _unwrap(ImageProvider<Object> image) =>
    image is ResizeImage ? _unwrap(image.imageProvider) : image;

List<ImageProvider<Object>> _imagesIn(WidgetTester tester, Finder within) => [
  for (final element
      in find.descendant(of: within, matching: find.byType(Image)).evaluate())
    _unwrap((element.widget as Image).image),
];

ArtworkLoader _loader(WidgetTester tester, CalendarHarness calendar) {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(CalendarScreen)),
  );
  return container
      .read(scopeProvider)!
      .instance(calendar.ids['Seerr']!)!
      .context
      .artwork;
}

void main() {
  group('the agenda', () {
    testWidgets('does not show or ask for anything while the option is off', (
      tester,
    ) async {
      final calendar = await _start(tester, on: false);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);

      expect(find.text('Far Film'), findsNothing);
      expect(find.text('Not in library'), findsNothing);
      expect(calendar.seerr!.asks, isEmpty);
      await _finish(tester, calendar);
    });

    testWidgets('lists them as outlined entries with the word and a plus', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.seerr!
        ..movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))])
        ..series([
          upcoming(
            8,
            'Far Show',
            DateTime(2026, 11, 29),
            type: DiscoveryMediaType.series,
          ),
        ]);
      await calendar.pump(tester);

      final film = _tile('Far Film');
      expect(film, findsOneWidget);
      expect(
        find.descendant(of: film, matching: find.text('Not in library')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: film,
          matching: find.byIcon(Icons.add_circle_outline),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: film,
          matching: find.text('Movie · Release date from Seerr'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: film, matching: find.byType(StateAccent)),
        findsNothing,
      );
      expect(
        find.descendant(of: film, matching: find.byType(StateBadge)),
        findsNothing,
      );
      final edge = Theme.of(tester.element(film)).colorScheme.outline;
      final outline = tester
          .widgetList<DecoratedBox>(
            find.descendant(of: film, matching: find.byType(DecoratedBox)),
          )
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .where(
            (decoration) =>
                decoration.border is Border &&
                (decoration.border! as Border).top.color == edge &&
                (decoration.border! as Border).top.width >= 1,
          );
      expect(outline, hasLength(1));
      expect(
        find.descendant(
          of: _tile('Far Show'),
          matching: find.text('Series premiere · Release date from Seerr'),
        ),
        findsOneWidget,
      );
      await _finish(tester, calendar);
    });

    testWidgets('puts them under the day heading after the library entries', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.release('Films', 'Library Film', DateTime(2026, 11, 28));
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);

      final heading = tester.getTopLeft(
        find.text('Saturday, November 28, 2026'),
      );
      final held = tester.getTopLeft(find.text('Library Film'));
      final extra = tester.getTopLeft(find.text('Far Film'));
      expect(held.dy, greaterThan(heading.dy));
      expect(extra.dy, greaterThan(held.dy));
      await _finish(tester, calendar);
    });

    testWidgets('gives a day with only these entries its own heading', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 12, 3))]);
      await calendar.pump(tester);

      expect(find.text('Thursday, December 3, 2026'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Far Film')).dy,
        greaterThan(
          tester.getTopLeft(find.text('Thursday, December 3, 2026')).dy,
        ),
      );
      await _finish(tester, calendar);
    });

    testWidgets('keeps the days in order across library and other entries', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.release('Films', 'Library Film', DateTime(2026, 12, 2));
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);

      expect(
        tester.getTopLeft(find.text('Far Film')).dy,
        lessThan(tester.getTopLeft(find.text('Library Film')).dy),
      );
      await _finish(tester, calendar);
    });

    testWidgets('does not say there is nothing on a day with these entries', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Today Film', _today)]);
      await calendar.pump(tester);

      expect(find.text('Today Film'), findsOneWidget);
      expect(find.text('No releases today.'), findsNothing);
      await _finish(tester, calendar);
    });

    testWidgets('says there is nothing today when nothing is listed', (
      tester,
    ) async {
      final calendar = await _start(tester);
      await calendar.pump(tester);

      expect(find.text('No releases today.'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('lists a title that is also in the library only once', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.release('Films', 'Dune', DateTime(2026, 11, 28));
      calendar.seerr!.movies([
        upcoming(7, 'Dune', DateTime(2026, 11, 28)),
        upcoming(8, 'Other', DateTime(2026, 11, 28)),
      ]);
      await calendar.pump(tester);

      expect(find.text('Dune'), findsOneWidget);
      expect(find.byType(NotInLibraryTile), findsOneWidget);
      expect(find.text('Other'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('leaves out what is available or already requested', (
      tester,
    ) async {
      final calendar = await _start(tester);
      final day = DateTime(2026, 11, 28);
      calendar.seerr!.movies([
        upcoming(1, 'Have It', day, availability: Availability.available),
        upcoming(2, 'Asked For', day, requestStatus: RequestStatus.pending),
        upcoming(3, 'Free', day),
      ]);
      await calendar.pump(tester);

      expect(find.byType(NotInLibraryTile), findsOneWidget);
      expect(find.text('Free'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('shows only the days it is asked for, and more on request', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([
        upcoming(1, 'Soon Film', DateTime(2026, 12, 20)),
        upcoming(2, 'Later Film', DateTime(2027, 1, 10)),
        upcoming(3, 'Past Film', DateTime(2026, 11, 20)),
      ]);
      await calendar.pump(tester);

      expect(find.text('Soon Film'), findsOneWidget);
      expect(find.text('Later Film'), findsNothing);
      expect(find.text('Past Film'), findsNothing);

      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show later days'));
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(find.text('Later Film'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('ends the shown days on the last day and not the day after', (
      tester,
    ) async {
      final calendar = await _start(tester, size: const Size(400, 4000));
      calendar.seerr!.movies([
        upcoming(1, 'Last Day Film', DateTime(2026, 12, 25)),
        upcoming(2, 'Day After Film', DateTime(2026, 12, 26)),
      ]);
      await calendar.pump(tester);

      expect(find.text('Last Day Film'), findsOneWidget);
      expect(find.text('Day After Film'), findsNothing);
      await _finish(tester, calendar);
    });

    testWidgets('keeps the library entries while the read is still going', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.release('Films', 'Library Film', DateTime(2026, 11, 28));
      final held = Completer<void>();
      calendar.seerr!
        ..held = held
        ..movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester, settle: false);
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Library Film'), findsOneWidget);
      expect(find.text('Far Film'), findsNothing);

      held.complete();
      await tester.pumpAndSettle();
      expect(find.text('Far Film'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('keeps the library entries when the read fails', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.release('Films', 'Library Film', DateTime(2026, 11, 28));
      calendar.seerr!
        ..failure = const Unreachable()
        ..movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);

      expect(find.text('Library Film'), findsOneWidget);
      expect(find.text('Far Film'), findsNothing);
      expect(find.byType(NotInLibraryTile), findsNothing);
      expect(find.text('Retry'), findsNothing);
      await _finish(tester, calendar);
    });

    testWidgets('keeps what was read when a later read fails', (tester) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);
      expect(find.text('Far Film'), findsOneWidget);

      calendar.seerr!.failure = const Unreachable();
      await _pull(tester);

      expect(find.text('Far Film'), findsOneWidget);
      await _options(tester);
      expect(
        find.text(
          'The releases that are not in your library could not be read.',
        ),
        findsOneWidget,
      );
      await _done(tester);
      await _finish(tester, calendar);
    });

    testWidgets('reads again on a pull, and only then', (tester) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);
      final first = calendar.seerr!.reads;
      expect(first, 2);

      await tester.pump(const Duration(minutes: 30));
      await tester.pump(const Duration(hours: 2));
      expect(calendar.seerr!.reads, first);

      calendar.seerr!.movies([
        upcoming(7, 'Far Film', DateTime(2026, 11, 28)),
        upcoming(9, 'Newer Film', DateTime(2026, 11, 29)),
      ]);
      await _pull(tester);

      expect(calendar.seerr!.reads, first * 2);
      expect(find.text('Newer Film'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('reads again when the app is resumed', (tester) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);
      final first = calendar.seerr!.reads;
      expect(first, 2);

      calendar.seerr!.movies([
        upcoming(7, 'Far Film', DateTime(2026, 11, 28)),
        upcoming(9, 'Newer Film', DateTime(2026, 11, 29)),
      ]);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(calendar.seerr!.reads, first * 2);
      expect(find.text('Newer Film'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('reads again on the refresh button of the calendar', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);
      final first = calendar.seerr!.reads;
      expect(first, 2);

      calendar.seerr!.movies([
        upcoming(7, 'Far Film', DateTime(2026, 11, 28)),
        upcoming(9, 'Newer Film', DateTime(2026, 11, 29)),
      ]);
      await tester.tap(find.byIcon(Icons.refresh));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(calendar.seerr!.reads, first * 2);
      expect(find.text('Newer Film'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('reads a bounded number of pages of each list', (tester) async {
      final calendar = await _start(tester, size: const Size(400, 4000));
      calendar.seerr!.pages[DiscoveryCategory.upcomingMovies] = [
        for (var page = 0; page < 8; page++)
          [upcoming(page + 1, 'Film $page', DateTime(2026, 11, 28))],
      ];
      calendar.seerr!.pages[DiscoveryCategory.upcomingSeries] = [
        for (var page = 0; page < 8; page++)
          [
            upcoming(
              page + 100,
              'Show $page',
              DateTime(2026, 11, 28),
              type: DiscoveryMediaType.series,
            ),
          ],
      ];
      await calendar.pump(tester);

      expect(notInLibraryPages, 3);
      expect(
        calendar.seerr!.asks.where(
          (ask) => ask.$1 == DiscoveryCategory.upcomingMovies,
        ),
        [
          for (var page = 1; page <= 3; page++)
            (DiscoveryCategory.upcomingMovies, page),
        ],
      );
      expect(
        calendar.seerr!.asks.where(
          (ask) => ask.$1 == DiscoveryCategory.upcomingSeries,
        ),
        hasLength(3),
      );
      expect(find.byType(NotInLibraryTile), findsNWidgets(6));
      await _finish(tester, calendar);
    });

    testWidgets('stops at the last page when there are fewer', (tester) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);

      expect(calendar.seerr!.asks, [
        (DiscoveryCategory.upcomingMovies, 1),
        (DiscoveryCategory.upcomingSeries, 1),
      ]);
      await _finish(tester, calendar);
    });
  });

  group('the options', () {
    testWidgets('offer the choice with a Seerr, off, and say whose dates', (
      tester,
    ) async {
      final calendar = await _start(tester, on: false);
      await calendar.pump(tester);
      await _options(tester);

      expect(find.text('Show releases not in my library'), findsOneWidget);
      expect(calendar.seerr!.asks, isEmpty);
      expect(
        find.textContaining('Release dates come from Seerr'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<SwitchListTile>(
              find.widgetWithText(
                SwitchListTile,
                'Show releases not in my library',
              ),
            )
            .value,
        isFalse,
      );
      await _done(tester);
      await _finish(tester, calendar);
    });

    testWidgets('do not offer the choice without a Seerr', (tester) async {
      final calendar = await _start(tester, on: false, withSeerr: false);
      await calendar.pump(tester);
      await _options(tester);

      expect(find.text('Premieres only'), findsOneWidget);
      expect(find.text('Show releases not in my library'), findsNothing);
      await _done(tester);
      await _finish(tester, calendar);
    });

    testWidgets('turn the entries on and off and keep the choice', (
      tester,
    ) async {
      final calendar = await _start(tester, on: false);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);
      expect(find.text('Far Film'), findsNothing);

      await _options(tester);
      await tester.tap(find.text('Show releases not in my library'));
      await tester.pumpAndSettle();
      await _done(tester);

      expect(find.text('Far Film'), findsOneWidget);
      final profile = await calendar.app.activeProfile;
      expect(
        (await calendar.app.services.preferences.calendarOptions(profile))
            .showNotInLibrary,
        isTrue,
      );

      final reads = calendar.seerr!.reads;
      await _options(tester);
      await tester.tap(find.text('Show releases not in my library'));
      await tester.pumpAndSettle();
      await _done(tester);

      expect(find.text('Far Film'), findsNothing);
      expect(calendar.seerr!.reads, reads);
      await tester.pump(const Duration(minutes: 5));
      expect(calendar.seerr!.reads, reads);
      await _finish(tester, calendar);
    });

    testWidgets('say a failed read in one quiet line and read again on Retry', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.seerr!
        ..failure = const Unreachable()
        ..movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);

      await _options(tester);
      expect(
        find.text(
          'The releases that are not in your library could not be read.',
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextButton, 'Retry'), findsOneWidget);
      final before = calendar.seerr!.reads;

      calendar.seerr!.failure = null;
      await tester.ensureVisible(find.widgetWithText(TextButton, 'Retry'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Retry'));
      await tester.pumpAndSettle();

      expect(calendar.seerr!.reads, before + 2);
      expect(
        find.text(
          'The releases that are not in your library could not be read.',
        ),
        findsNothing,
      );
      await _done(tester);
      expect(find.text('Far Film'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('give the failed line a live region and Retry 48 dp', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final calendar = await _start(tester);
      calendar.seerr!
        ..failure = const Unreachable()
        ..movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);

      await _options(tester);
      final line = find.text(
        'The releases that are not in your library could not be read.',
      );
      expect(
        tester
            .getSemantics(line)
            .getSemanticsData()
            .flagsCollection
            .isLiveRegion,
        isTrue,
      );
      final retry = find.widgetWithText(TextButton, 'Retry');
      await tester.ensureVisible(retry);
      await tester.pumpAndSettle();
      final size = tester.getSize(retry);
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
      semantics.dispose();
      await _finish(tester, calendar);
    });

    testWidgets('say nothing about a failure while the option is off', (
      tester,
    ) async {
      final calendar = await _start(tester, on: false);
      calendar.seerr!.failure = const Unreachable();
      await calendar.pump(tester);
      await _options(tester);

      expect(
        find.text(
          'The releases that are not in your library could not be read.',
        ),
        findsNothing,
      );
      await _done(tester);
      await _finish(tester, calendar);
    });
  });

  group('an entry', () {
    testWidgets('opens the title page of Seerr on a tap', (tester) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);

      await tester.tap(find.text('Far Film'));
      await tester.pumpAndSettle();

      expect(find.text('details of title-7'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('reads again when the title page is closed', (tester) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);
      final before = calendar.seerr!.reads;

      await tester.tap(find.text('Far Film'));
      await tester.pumpAndSettle();
      GoRouter.of(tester.element(find.text('details of title-7'))).pop();
      await tester.pumpAndSettle();

      expect(calendar.seerr!.reads, before + 2);
      await _finish(tester, calendar);
    });

    testWidgets('offers the quick sheet on a long press', (tester) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);

      await tester.longPress(find.text('Far Film'));
      await tester.pumpAndSettle();

      expect(find.text('Quick look at Far Film'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Request'), findsOneWidget);
      expect(find.text('Open page'), findsOneWidget);
      expect(find.text('Not in library'), findsWidgets);

      await tester.tap(find.text('Open page'));
      await tester.pumpAndSettle();
      expect(find.text('details of title-7'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('requests from the quick sheet through the request form', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);
      final before = calendar.seerr!.reads;

      await tester.longPress(find.text('Far Film'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Request'));
      await tester.pumpAndSettle();

      expect(find.text('details of request-7'), findsOneWidget);
      expect(calendar.seerr!.reads, before);

      calendar.seerr!.movies(const []);
      GoRouter.of(tester.element(find.text('details of request-7'))).pop();
      await tester.pumpAndSettle();

      expect(calendar.seerr!.reads, before + 2);
      expect(find.text('Far Film'), findsNothing);
      await _finish(tester, calendar);
    });

    testWidgets('offers no Request when the account may not request', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.seerr!
        ..permissions = {}
        ..movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);

      await tester.longPress(find.text('Far Film'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(FilledButton, 'Request'), findsNothing);
      expect(find.text('Open page'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('offers no Request when the service cannot take one', (
      tester,
    ) async {
      final calendar = await _start(tester, requests: false);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);

      await tester.longPress(find.text('Far Film'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(FilledButton, 'Request'), findsNothing);
      expect(find.text('Open page'), findsOneWidget);
      await tester.tap(find.text('Open page'));
      await tester.pumpAndSettle();
      expect(find.text('details of title-7'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('offers the quick sheet on a swipe in the agenda', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);

      await tester.drag(find.text('Far Film'), const Offset(300, 0));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(FilledButton, 'Request'), findsOneWidget);
      expect(find.text('Far Film'), findsWidgets);
      await _finish(tester, calendar);
    });

    testWidgets('offers the quick request to a screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);

      final data = tester
          .getSemantics(find.byType(NotInLibraryTile).first)
          .getSemanticsData();
      expect(data.customSemanticsActionIds, isNotNull);
      final labels = [
        for (final id in data.customSemanticsActionIds!)
          CustomSemanticsAction.getAction(id)!.label,
      ];
      expect(labels, contains('Quick request Far Film'));
      semantics.dispose();
      await _finish(tester, calendar);
    });

    testWidgets('is at least 48 dp tall to tap', (tester) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester);

      expect(
        tester.getSize(find.byType(ListTile).first).height,
        greaterThanOrEqualTo(48),
      );
      await _finish(tester, calendar);
    });
  });

  group('the month', () {
    testWidgets('marks a day with a plus and a count, in words too', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final calendar = await _start(tester);
      calendar.seerr!.movies([
        upcoming(1, 'One', _today),
        upcoming(2, 'Two', _today),
        upcoming(3, 'Three', DateTime(2026, 11, 27)),
      ]);
      await calendar.pump(tester, tab: CalendarTab.month);

      expect(
        find.descendant(
          of: find.byType(MonthGrid),
          matching: find.byType(UnlistedMarker),
        ),
        findsNWidgets(2),
      );
      expect(
        find.descendant(
          of: find.byType(UnlistedMarker),
          matching: find.byIcon(Icons.add_circle_outline),
        ),
        findsNWidgets(2),
      );
      expect(
        find.descendant(
          of: find.byType(UnlistedMarker).first,
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(UnlistedMarker).last,
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          RegExp(r'Thursday, November 26, 2026, Today, 2 not in library'),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          RegExp(r'Friday, November 27, 2026, 1 not in library'),
        ),
        findsOneWidget,
      );
      semantics.dispose();
      await _finish(tester, calendar);
    });

    testWidgets('shows no marker while the option is off', (tester) async {
      final calendar = await _start(tester, on: false);
      calendar.seerr!.movies([upcoming(1, 'One', _today)]);
      await calendar.pump(tester, tab: CalendarTab.month);

      expect(find.byType(UnlistedMarker), findsNothing);
      await _finish(tester, calendar);
    });

    testWidgets('lists the entries of the chosen day after the library', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.release('Films', 'Library Film', _today);
      calendar.seerr!.movies([
        upcoming(1, 'One', _today),
        upcoming(3, 'Three', DateTime(2026, 11, 27)),
      ]);
      await calendar.pump(tester, tab: CalendarTab.month);

      expect(_tile('One'), findsOneWidget);
      expect(_tile('Three'), findsNothing);
      expect(
        tester.getTopLeft(find.text('One')).dy,
        greaterThan(tester.getTopLeft(find.text('Library Film')).dy),
      );

      await tester.tap(find.text('27'));
      await tester.pumpAndSettle();
      expect(_tile('Three'), findsOneWidget);
      expect(_tile('One'), findsNothing);
      await _finish(tester, calendar);
    });

    testWidgets('marks the days of the next month that the grid shows', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final calendar = await _start(tester);
      calendar.seerr!.movies([
        upcoming(1, 'First of December', DateTime(2026, 12, 1)),
        upcoming(2, 'Fifth of December', DateTime(2026, 12, 5)),
        upcoming(3, 'Sixth of December', DateTime(2026, 12, 6)),
      ]);
      await calendar.pump(tester, tab: CalendarTab.month);

      expect(find.byType(UnlistedMarker), findsNWidgets(2));
      expect(
        find.bySemanticsLabel(
          RegExp(r'Saturday, December 5, 2026, 1 not in library'),
        ),
        findsOneWidget,
      );
      semantics.dispose();
      await _finish(tester, calendar);
    });

    testWidgets('does not mark a day outside the month grid', (tester) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(1, 'Far', DateTime(2027, 3, 3))]);
      await calendar.pump(tester, tab: CalendarTab.month);

      expect(find.byType(UnlistedMarker), findsNothing);
      await _finish(tester, calendar);
    });
  });

  group('the week', () {
    testWidgets('puts an entry in its day with the word, outlined', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.release('Films', 'Library Film', DateTime(2026, 11, 26));
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester, tab: CalendarTab.week);

      final cell = _cell('Far Film');
      expect(cell, findsOneWidget);
      expect(
        find.descendant(of: cell, matching: find.text('Not in library')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: cell,
          matching: find.byIcon(Icons.add_circle_outline),
        ),
        findsOneWidget,
      );
      expect(tester.getSize(cell).height, greaterThanOrEqualTo(48));
      final edge = Theme.of(tester.element(cell)).colorScheme.outline;
      final outline = tester
          .widgetList<DecoratedBox>(
            find.descendant(of: cell, matching: find.byType(DecoratedBox)),
          )
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .where(
            (decoration) =>
                decoration.border is Border &&
                (decoration.border! as Border).top.color == edge &&
                (decoration.border! as Border).top.width >= 1,
          );
      expect(outline, hasLength(1));
      await _finish(tester, calendar);
    });

    testWidgets('offers the quick request to a screen reader on a cell', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester, tab: CalendarTab.week);

      final data = tester.getSemantics(_cell('Far Film')).getSemanticsData();
      expect(data.customSemanticsActionIds, isNotNull);
      final labels = [
        for (final id in data.customSemanticsActionIds!)
          CustomSemanticsAction.getAction(id)!.label,
      ];
      expect(labels, contains('Quick request Far Film'));
      semantics.dispose();
      await _finish(tester, calendar);
    });

    testWidgets('keeps the first and the last day of the week', (tester) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([
        upcoming(1, 'Sunday Film', DateTime(2026, 11, 22)),
        upcoming(2, 'Saturday Film', DateTime(2026, 11, 28)),
        upcoming(3, 'Before Film', DateTime(2026, 11, 21)),
        upcoming(4, 'After Film', DateTime(2026, 11, 29)),
      ]);
      await calendar.pump(tester, tab: CalendarTab.week);

      expect(find.byType(NotInLibraryCell), findsNWidgets(2));
      expect(_cell('Sunday Film'), findsOneWidget);
      expect(_cell('Saturday Film'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('opens the title page from a cell', (tester) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester, tab: CalendarTab.week);

      await tester.ensureVisible(_cell('Far Film'));
      await tester.pumpAndSettle();
      await tester.tap(_cell('Far Film'));
      await tester.pumpAndSettle();

      expect(find.text('details of title-7'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('offers the quick sheet on a long press of a cell', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester, tab: CalendarTab.week);

      await tester.ensureVisible(_cell('Far Film'));
      await tester.pumpAndSettle();
      await tester.longPress(_cell('Far Film'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(FilledButton, 'Request'), findsOneWidget);
      await _finish(tester, calendar);
    });

    testWidgets('says what a cell is to a screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      final calendar = await _start(tester);
      calendar.seerr!.movies([upcoming(7, 'Far Film', DateTime(2026, 11, 28))]);
      await calendar.pump(tester, tab: CalendarTab.week);

      expect(
        find.bySemanticsLabel('Far Film, Movie, not in library'),
        findsOneWidget,
      );
      semantics.dispose();
      await _finish(tester, calendar);
    });

    testWidgets('lists a title that is not in the library once', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.release('Films', 'Dune', DateTime(2026, 11, 28));
      calendar.seerr!.movies([upcoming(7, 'Dune', DateTime(2026, 11, 28))]);
      await calendar.pump(tester, tab: CalendarTab.week);

      expect(find.byType(NotInLibraryCell), findsNothing);
      await _finish(tester, calendar);
    });
  });

  group('the pictures', () {
    testWidgets('are asked of the artwork loader when artwork is on', (
      tester,
    ) async {
      final calendar = await _start(tester);
      calendar.seerr!.movies([
        upcoming(7, 'Far Film', DateTime(2026, 11, 28), poster: true),
      ]);
      await calendar.pump(tester);

      final images = _imagesIn(tester, _tile('Far Film'));
      expect(images, hasLength(1));
      final poster = MediaImage(
        type: MediaImageType.poster,
        remoteUrl: Uri.parse('https://images.invalid/7.jpg'),
      );
      expect(images.single, _loader(tester, calendar).image(poster));
      await _finish(tester, calendar);
    });

    testWidgets('are not asked for at all when artwork is off', (tester) async {
      final calendar = await _start(tester);
      await calendar.app.services.preferences.setLoadThirdPartyArtwork(false);
      calendar.seerr!.movies([
        upcoming(7, 'Far Film', DateTime(2026, 11, 28), poster: true),
      ]);
      await calendar.pump(tester);

      expect(_tile('Far Film'), findsOneWidget);
      expect(_imagesIn(tester, _tile('Far Film')), isEmpty);
      expect(
        find.descendant(
          of: _tile('Far Film'),
          matching: find.byType(PosterThumbnail),
        ),
        findsOneWidget,
      );
      expect(find.byType(Image), findsNothing);
      await _finish(tester, calendar);
    });

    testWidgets('are not asked for in the week when artwork is off', (
      tester,
    ) async {
      final calendar = await _start(tester);
      await calendar.app.services.preferences.setLoadThirdPartyArtwork(false);
      calendar.seerr!.movies([
        upcoming(7, 'Far Film', DateTime(2026, 11, 28), poster: true),
      ]);
      await calendar.pump(tester, tab: CalendarTab.week);

      expect(_cell('Far Film'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      await _finish(tester, calendar);
    });
  });

  group('at large text', () {
    const long = 'A very long film title that has to wrap onto several lines';
    for (final theme in ['light', 'dark', 'true black']) {
      for (final scale in [1.0, 1.5, 2.0, 3.0]) {
        for (final tab in [
          CalendarTab.agenda,
          CalendarTab.week,
          CalendarTab.month,
        ]) {
          testWidgets('${tab.name} fits 320 dp at ${scale * 100}% in $theme', (
            tester,
          ) async {
            final semantics = tester.ensureSemantics();
            tester.platformDispatcher.platformBrightnessTestValue =
                theme == 'light' ? Brightness.light : Brightness.dark;
            addTearDown(
              tester.platformDispatcher.clearPlatformBrightnessTestValue,
            );
            final calendar = await _start(tester, size: const Size(320, 640));
            calendar.release('Films', 'Library Film', _today);
            calendar.seerr!
              ..movies([
                upcoming(7, long, _today, poster: true),
                upcoming(8, 'Short', _today),
              ])
              ..series([
                upcoming(
                  9,
                  'A show',
                  DateTime(2026, 11, 27),
                  type: DiscoveryMediaType.series,
                ),
              ]);
            await calendar.pump(
              tester,
              tab: tab,
              textScale: scale,
              trueBlack: theme == 'true black',
            );

            final title = find.textContaining('A very long film');
            for (var i = 0; i < 12 && title.evaluate().isEmpty; i++) {
              await tester.drag(
                find.byType(ListView).first,
                const Offset(0, -200),
              );
              await tester.pumpAndSettle();
            }
            expect(tester.takeException(), isNull);
            if (tab != CalendarTab.month) {
              expect(title, findsWidgets);
              expectTextFits(title);
              expectTextFits(find.text('Not in library').first);
            }
            await expectAccessibleThroughout(tester);
            semantics.dispose();
            await _finish(tester, calendar);
          });
        }
      }
    }
  });
}
