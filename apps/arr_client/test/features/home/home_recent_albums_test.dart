library;

import 'package:arr_client/features/calendar/calendar_tiles.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import '../activity/queue/support.dart' show step;
import 'service_tiles_test.dart' show noon, tapTile;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.wanted,
  CapabilityKind.library,
  CapabilityKind.lookup,
  CapabilityKind.history,
};

const _capped = 'Showing the latest 3 albums. Older albums are not shown.';

void _albums(HomeHarness home, int count) {
  for (var id = 1; id <= count; id++) {
    home.imported(
      'Music',
      'Artist - Album $id',
      DateTime(2026, 11, 24, 18).subtract(Duration(hours: id)),
      id: id,
    );
  }
}

Future<HomeHarness> _home(
  WidgetTester tester, {
  int albums = 3,
  ImportCoverage? coverage,
  ServiceFailure? interruption,
  Size size = const Size(400, 3600),
  double textScale = 1,
  bool trueBlack = false,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    names: const ['Music'],
    size: size,
    category: ModuleCategory.music,
    itemKind: MediaKind.album,
    offers: _offers,
  );
  _albums(home, albums);
  home.server('Music')
    ..importCoverage = coverage
    ..importInterruption = interruption;
  await home.pump(tester, textScale: textScale, trueBlack: trueBlack);
  return home;
}

Future<HomeHarness> _page(
  WidgetTester tester, {
  int albums = 3,
  ImportCoverage? coverage,
  ServiceFailure? interruption,
  Size size = const Size(400, 4000),
  bool trueBlack = false,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    names: const ['Music'],
    size: size,
    category: ModuleCategory.music,
    itemKind: MediaKind.album,
    offers: _offers,
  );
  _albums(home, albums);
  home.server('Music')
    ..importCoverage = coverage
    ..importInterruption = interruption;
  await home.pump(tester, overview: false, trueBlack: trueBlack);
  await tapTile(tester, 'Music');
  await tester.pumpAndSettle();
  return home;
}

void main() {
  group('Home, Recently added', () {
    testWidgets('says the list is cut short when the read hit its limit', (
      tester,
    ) async {
      final home = await _home(tester, coverage: ImportCoverage.capped);

      expect(find.text(_capped), findsOneWidget);
      expect(find.text('Artist - Album 3'), findsOneWidget);
      await home.stop(tester);
    });

    testWidgets('says nothing of the sort when the read was complete', (
      tester,
    ) async {
      final home = await _home(tester, coverage: ImportCoverage.complete);

      expect(find.textContaining('Older albums are not shown'), findsNothing);
      expect(find.text('Artist - Album 3'), findsOneWidget);
      await home.stop(tester);
    });

    testWidgets('says nothing of the sort for a service that reads one page', (
      tester,
    ) async {
      final home = await _home(tester);

      expect(find.textContaining('Older albums are not shown'), findsNothing);
      await home.stop(tester);
    });

    testWidgets('names the one count of a single album', (tester) async {
      final home = await _home(
        tester,
        albums: 1,
        coverage: ImportCoverage.capped,
      );

      expect(
        find.text('Showing the latest album. Older albums are not shown.'),
        findsOneWidget,
      );
      await home.stop(tester);
    });

    testWidgets('keeps the albums read and offers Retry when a later page '
        'failed', (tester) async {
      final home = await _home(
        tester,
        coverage: ImportCoverage.interrupted,
        interruption: const ServerError(statusCode: 500),
      );

      expect(find.text('Artist - Album 1'), findsOneWidget);
      expect(find.text('Artist - Album 3'), findsOneWidget);
      expect(find.text(_capped), findsOneWidget);
      expect(find.text('Nothing has been added yet.'), findsNothing);
      final retry = find.widgetWithText(TextButton, 'Retry');
      expect(retry, findsOneWidget);

      final server = home.server('Music');
      final before = server.recentReads;
      server
        ..importCoverage = ImportCoverage.complete
        ..importInterruption = null;
      await tester.tap(retry);
      await step(tester);

      expect(server.recentReads, before + 1);
      expect(find.widgetWithText(TextButton, 'Retry'), findsNothing);
      expect(find.text(_capped), findsNothing);
      expect(find.text('Artist - Album 3'), findsOneWidget);
      await home.stop(tester);
    });

    testWidgets('builds only the rows it shows, with many albums read', (
      tester,
    ) async {
      final home = await _home(
        tester,
        albums: 40,
        coverage: ImportCoverage.capped,
      );

      expect(find.byType(ImportTile, skipOffstage: false), findsNWidgets(5));
      expect(
        find.text(
          'Showing the latest 5 albums. Older albums are not shown.',
          skipOffstage: false,
        ),
        findsOneWidget,
      );
      await home.stop(tester);
    });

    testWidgets('reads the note aloud as one label', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _home(tester, coverage: ImportCoverage.capped);

      expect(find.bySemanticsLabel(_capped), findsOneWidget);
      semantics.dispose();
      await home.stop(tester);
    });
  });

  group('Music page, Recently added', () {
    testWidgets('says the list is cut short when the read hit its limit', (
      tester,
    ) async {
      final home = await _page(tester, coverage: ImportCoverage.capped);

      expect(find.text(_capped), findsOneWidget);
      expect(find.text('Artist - Album 2'), findsWidgets);
      await home.stop(tester);
    });

    testWidgets('says nothing of the sort when the read was complete', (
      tester,
    ) async {
      final home = await _page(tester, coverage: ImportCoverage.complete);

      expect(find.textContaining('Older albums are not shown'), findsNothing);
      await home.stop(tester);
    });

    testWidgets('keeps the albums read and offers Retry when a later page '
        'failed', (tester) async {
      final home = await _page(
        tester,
        coverage: ImportCoverage.interrupted,
        interruption: const ServerError(statusCode: 500),
      );

      expect(find.text('Artist - Album 2'), findsWidgets);
      expect(find.text(_capped), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Retry'), findsOneWidget);
      await home.stop(tester);
    });

    testWidgets('builds only the covers near the screen, of many albums', (
      tester,
    ) async {
      final home = await _page(
        tester,
        albums: 40,
        coverage: ImportCoverage.capped,
      );

      final built = tester
          .widgetList(find.byType(PosterCard, skipOffstage: false))
          .length;
      expect(built, greaterThan(0));
      expect(built, lessThan(10));
      await home.stop(tester);
    });
  });

  for (final (name, dark, black, onHome) in [
    ('light', false, false, true),
    ('dark', true, false, true),
    ('true black', true, true, true),
    ('light', false, false, false),
    ('dark', true, false, false),
    ('true black', true, true, false),
  ]) {
    final surface = onHome ? 'Home' : 'Music page';
    testWidgets('$surface fits 320dp from 100% to 300% text, $name', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      const failure = ServerError(statusCode: 500);
      final home = onHome
          ? await _home(
              tester,
              coverage: ImportCoverage.interrupted,
              interruption: failure,
              size: const Size(320, 6000),
              trueBlack: black,
            )
          : await _page(
              tester,
              coverage: ImportCoverage.interrupted,
              interruption: failure,
              size: const Size(320, 6000),
              trueBlack: black,
            );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(find.text(_capped));
        expectTextFits(find.text('Artist - Album 1'));
      }
      await expectAccessibleThroughout(
        tester,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      semantics.dispose();
      await home.stop(tester);
    });
  }
}
