library;

import 'package:arr_client/features/home/services_strip.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/navigation_test.dart' show usePhone;
import '../../app/support.dart';
import '../activity/queue/support.dart' show entry, step;
import 'support.dart';

final noon = DateTime(2026, 11, 26, 12);

Finder inTiles(String text) =>
    find.descendant(of: find.byType(ServicesStrip), matching: find.text(text));

Finder tile(String name) =>
    find.ancestor(of: inTiles(name), matching: find.byType(InkWell));

Future<void> tapTile(WidgetTester tester, String name) async {
  await tester.scrollUntilVisible(
    inTiles(name),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(inTiles(name).first);
  await tester.pump();
  await tester.tap(inTiles(name).first);
}

String location(WidgetTester tester) {
  final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
  final router = app.routerConfig! as GoRouter;
  return router.routerDelegate.currentConfiguration.last.matchedLocation;
}

const _everything = {
  CapabilityKind.library,
  CapabilityKind.lookup,
  CapabilityKind.queue,
  CapabilityKind.history,
  CapabilityKind.wanted,
  CapabilityKind.calendar,
  CapabilityKind.health,
};

void main() {
  testWidgets('has a quiet item for each service and no counter', (
    tester,
  ) async {
    final home = await HomeHarness.start(
      tester,
      now: noon,
      size: const Size(400, 1400),
    );
    home.server('Films').queue.items = [entry(1, 'One'), entry(2, 'Two')];
    home.imported('Films', 'Anchor', noon);
    home.release('Films', 'Next', DateTime(2026, 11, 28));
    home.server('Shows').issues = const [
      HealthIssue(
        source: 'Indexers',
        level: HealthLevel.warning,
        message: 'No indexers',
      ),
    ];
    await home.pump(tester);

    expect(find.text('Your services'), findsOneWidget);
    expect(inTiles('Films'), findsOneWidget);
    expect(inTiles('Shows'), findsOneWidget);
    expect(find.text('2 downloading'), findsNothing);
    expect(find.text('1 new today'), findsNothing);
    expect(find.text('1 coming up'), findsNothing);
    expect(find.text('Connected'), findsNothing);
    expect(find.text('Warning'), findsNothing);
    expect(find.text('1 problem'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('says a service whose titles were not read, and leaves the '
      'others as they are', (tester) async {
    final home = await HomeHarness.start(
      tester,
      now: noon,
      size: const Size(400, 800),
    );
    final semantics = tester.ensureSemantics();
    home.imported('Films', 'Anchor', noon);
    home.server('Shows').failure = const ServerError(statusCode: 500);
    await home.pump(tester);
    await tester.pump(const Duration(seconds: 10));

    expect(
      tester.getSemantics(tile('Shows').first).label,
      'home, Shows, Could not read titles',
    );
    expect(inTiles('Could not read titles'), findsOneWidget);
    expect(tester.getSemantics(tile('Films').first).label, 'home, Films');
    expect(find.text('Problem'), findsNothing);
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('says that a service is not reachable or not allowed in', (
    tester,
  ) async {
    usePhone(tester);
    final down = FakeModule('down', offers: movies.offers)
      ..failure = const Unreachable();
    final refused = FakeModule('refused', offers: movies.offers)
      ..failure = const AuthFailed();
    final app = await TestApp.start(tester, modules: [down, refused]);
    await app.add(down, 'Attic');
    await app.add(refused, 'Cellar');
    await app.pump(tester);
    await settle(tester);
    await tester.pumpAndSettle();

    expect(inTiles('Not reachable'), findsOneWidget);
    expect(inTiles('Sign in again'), findsOneWidget);
    expect(find.text('Problem'), findsNothing);
    expect(find.text('Unauthorised'), findsNothing);
    expect(find.byIcon(Icons.cloud_off_outlined), findsWidgets);
    expect(find.byIcon(Icons.lock_outline), findsWidgets);
    await app.stop(tester);
  });

  testWidgets('welcomes with the service logos when there is none', (
    tester,
  ) async {
    usePhone(tester);
    final app = await TestApp.start(tester);
    await app.pump(tester);

    expect(find.byType(ServicesStrip), findsNothing);
    expect(find.text('Welcome'), findsOneWidget);
    expect(find.text('Add service'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('leaves a disabled service out, and says if all are', (
    tester,
  ) async {
    usePhone(tester);
    final app = await TestApp.start(tester);
    await app.add(movies, 'Films', enabled: false);
    await app.pump(tester);

    expect(find.text('Films'), findsNothing);
    expect(
      find.text('All services in this profile are disabled.'),
      findsOneWidget,
    );
    expect(find.text('Manage services'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('shows only the services of the active profile', (tester) async {
    usePhone(tester);
    final app = await TestApp.start(tester);
    await app.add(movies, 'Films');
    final away = await app.addProfile('Away');
    await app.add(series, 'Shows', profileId: away);
    await app.pump(tester);
    expect(inTiles('Shows'), findsNothing);

    await app.services.registry.switchTo(away);
    await tester.pumpAndSettle();
    await settle(tester);

    expect(inTiles('Shows'), findsOneWidget);
    expect(inTiles('Films'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('is one row that scrolls sideways, at any width', (tester) async {
    final home = await HomeHarness.start(
      tester,
      now: noon,
      names: const ['Films', 'Shows', 'Attic', 'Loft', 'Cellar'],
      size: const Size(1000, 800),
    );
    await home.pump(tester);
    final names = ['Films', 'Shows', 'Attic'];
    final wide = [
      for (final name in names) tester.getTopLeft(tile(name).first),
    ];
    expect(wide[1].dy, wide[0].dy);
    expect(wide[2].dy, wide[0].dy);
    expect(wide[1].dx, greaterThan(wide[0].dx));

    tester.view.physicalSize = const Size(320, 800);
    await tester.pumpAndSettle();
    final narrow = [
      for (final name in ['Films', 'Shows'])
        tester.getTopLeft(tile(name).first),
    ];
    expect(narrow[1].dy, narrow[0].dy);
    expect(narrow[1].dx, greaterThan(narrow[0].dx));
    expect(tester.takeException(), isNull);
    await home.stop(tester);
  });

  testWidgets('is one labelled button for each service', (tester) async {
    final home = await HomeHarness.start(
      tester,
      now: noon,
      names: const ['Films'],
      size: const Size(400, 800),
    );
    final semantics = tester.ensureSemantics();
    home.imported('Films', 'Anchor', noon);
    await home.pump(tester);

    expect(
      tester.getSemantics(tile('Films').first),
      isSemantics(
        label: 'home, Films',
        hint: 'Opens Films',
        isButton: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
    await home.stop(tester);
  });

  for (final (name, dark) in [('light', false), ('dark', true)]) {
    testWidgets('is accessible at 320dp and 200% text, $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final home = await HomeHarness.start(
        tester,
        now: noon,
        names: const ['A film server with a rather long name', 'Shows'],
        size: const Size(320, 1400),
      );
      final semantics = tester.ensureSemantics();
      home.server('Shows').failure = const Unreachable();
      await home.pump(tester, textScale: 2);

      expect(tester.takeException(), isNull);
      expect(find.text('A film server with a rather long name'), findsOne);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
      await home.stop(tester);
    });
  }

  group('the page of a service', () {
    testWidgets('opens from its item, and shows only its own', (tester) async {
      final home = await HomeHarness.start(
        tester,
        now: noon,
        size: const Size(400, 1200),
      );
      home.imported('Films', 'Anchor Landing', noon);
      home.imported('Shows', 'Orchard Landing', noon, id: 2);
      home.server('Shows').queue.items = [entry(1, 'Other download')];
      await home.pump(tester);

      await tester.tap(tile('Films').first);
      await tester.pumpAndSettle();

      expect(location(tester), '/service/${home.ids['Films']}');
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Films')),
        findsOneWidget,
      );
      expect(find.text('Downloaded today'), findsOneWidget);
      expect(find.text('Anchor Landing'), findsNWidgets(2));
      expect(find.text('Orchard Landing'), findsNothing);
      expect(find.text('Other download'), findsNothing);
      await home.stop(tester);
    });

    testWidgets('goes back to Home', (tester) async {
      final home = await HomeHarness.start(tester, now: noon);
      await home.pump(tester);
      await tester.tap(tile('Films').first);
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(location(tester), '/');
      expect(find.text('Shows'), findsOneWidget);
      await home.stop(tester);
    });

    testWidgets('is not one of two views of Home', (tester) async {
      final home = await HomeHarness.start(tester, now: noon);
      await home.pump(tester);

      expect(find.text('Overview'), findsNothing);
      expect(find.byType(SegmentedButton<Object?>), findsNothing);
      expect(find.text('Show on Home'), findsNothing);
      expect(tile('Films'), findsWidgets);
      await home.stop(tester);
    });

    final shortcuts = <String, String>{
      'Calendar': '/calendar?tab=agenda',
      'Wanted': '/more/wanted',
      'Queue': '/activity?tab=queue',
      'History': '/activity?tab=history',
      'Search and add': '/search',
    };
    for (final MapEntry(key: label, value: path) in shortcuts.entries) {
      testWidgets('leads to $label', (tester) async {
        final home = await HomeHarness.start(
          tester,
          now: noon,
          names: const ['Films'],
          size: const Size(400, 1200),
          category: ModuleCategory.indexers,
          offers: _everything,
        );
        await home.pump(tester);
        await tester.tap(tile('Films').first);
        await tester.pumpAndSettle();

        final row = find.widgetWithText(ListTile, label);
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        await tester.tap(row);
        await step(tester);

        expect(location(tester), path.split('?').first);
        await home.stop(tester);
      });
    }

    testWidgets('offers the library of a service that has one', (tester) async {
      final home = await HomeHarness.start(
        tester,
        now: noon,
        names: const ['Films'],
        size: const Size(400, 1200),
        category: ModuleCategory.indexers,
        offers: _everything,
      );
      await home.pump(tester);
      await tester.tap(tile('Films').first);
      await tester.pumpAndSettle();

      expect(find.widgetWithText(ListTile, 'Library'), findsOneWidget);
      await home.stop(tester);
    });

    for (final unmatched in [true, false]) {
      testWidgets(
        '${unmatched ? 'offers' : 'does not offer'} unmatched files',
        (tester) async {
          final home = await HomeHarness.start(
            tester,
            now: noon,
            names: const ['Films'],
            size: const Size(400, 4000),
            category: ModuleCategory.books,
            offers: _everything,
          );
          if (unmatched) {
            home.server('Films').library = UnmappedLibrary(home.ids['Films']!);
          }
          await home.pump(tester);
          await tester.tap(tile('Films').first);
          await tester.pumpAndSettle();

          expect(find.widgetWithText(FilledButton, 'Library'), findsOneWidget);
          await openServiceMore(tester);
          expect(
            find.widgetWithText(ListTile, 'Unmatched files'),
            unmatched ? findsOneWidget : findsNothing,
          );
          await home.stop(tester);
        },
      );
    }

    testWidgets('offers only what the service provides', (tester) async {
      final home = await HomeHarness.start(
        tester,
        now: noon,
        names: const ['Films'],
        size: const Size(400, 1200),
        offers: {CapabilityKind.health},
      );
      await home.pump(tester);
      await tester.tap(tile('Films').first);
      await tester.pumpAndSettle();

      expect(find.widgetWithText(ListTile, 'Library'), findsNothing);
      expect(find.widgetWithText(ListTile, 'Calendar'), findsNothing);
      expect(find.widgetWithText(ListTile, 'Queue'), findsNothing);
      expect(find.widgetWithText(ListTile, 'Service settings'), findsOneWidget);
      await home.stop(tester);
    });
  });
}
