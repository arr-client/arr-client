import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import 'support.dart';

Finder _tab(String label) =>
    find.descendant(of: find.byType(TabBar), matching: find.text(label));

Finder _spoken(String label) => find.descendant(
  of: find.byType(TabBar),
  matching: find.bySemanticsLabel(RegExp('^${RegExp.escape(label)}\n')),
);

Future<void> _choose(WidgetTester tester, String button, String option) async {
  await openOptions(tester);
  expect(find.text(button), findsOneWidget);
  await tester.ensureVisible(find.text(option).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void main() {
  group('the count of a list', () {
    testWidgets('is the total of the server, with what is loaded', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final wanted = await WantedHarness.start(tester, names: ['Shows']);
      wanted.server('Shows')
        ..missing = [
          [wanted.episode('Shows', 1), wanted.episode('Shows', 2)],
          [wanted.episode('Shows', 3)],
        ]
        ..missingTotal = 412;
      await wanted.pump(tester);

      expect(find.text('412 episodes missing'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsWidgets);
      expect(find.text('Showing 2 of 412'), findsOneWidget);
      expect(_tab('Not here yet 412'), findsOneWidget);
      expect(_spoken('Not here yet, 412'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Show more of Shows, 410 remain'),
        findsOneWidget,
      );

      await tester.tap(find.text('Show more'));
      await tester.pumpAndSettle();
      expect(find.text('Showing 2 of 412'), findsNothing);
      expect(find.text('412 episodes missing'), findsOneWidget);
      semantics.dispose();
      await wanted.stop(tester);
    });

    testWidgets('says one in the singular and nothing for zero', (
      tester,
    ) async {
      final wanted = await WantedHarness.start(tester, names: ['Shows']);
      wanted.server('Shows')
        ..missing = [
          [wanted.episode('Shows', 1)],
        ]
        ..missingTotal = 1;
      await wanted.pump(tester);
      expect(find.text('1 episode missing'), findsOneWidget);
      expect(_tab('Not here yet 1'), findsOneWidget);
      expect(find.textContaining('Showing'), findsNothing);
      await wanted.stop(tester);
    });

    testWidgets('is left out for an empty list, but the tab says 0', (
      tester,
    ) async {
      final wanted = await WantedHarness.start(tester, names: ['Shows']);
      wanted.server('Shows').missingTotal = 0;
      await wanted.pump(tester);
      expect(find.textContaining('episodes missing'), findsNothing);
      expect(find.text('Nothing is missing.'), findsOneWidget);
      expect(_tab('Not here yet 0'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('is left out when the server gave no total and more is '
        'to come', (tester) async {
      final wanted = await WantedHarness.start(tester, names: ['Shows']);
      wanted.server('Shows').missing = [
        [wanted.episode('Shows', 1)],
        [wanted.episode('Shows', 2)],
      ];
      await wanted.pump(tester);
      expect(find.textContaining('missing'), findsNothing);
      expect(find.text('Showing 1'), findsOneWidget);
      expect(_tab('Not here yet'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('remain')), findsNothing);
      await wanted.stop(tester);
    });

    testWidgets('is left out for a whole read without a total', (tester) async {
      final wanted = await WantedHarness.start(tester, names: ['Shows']);
      wanted.server('Shows').missing = [
        [wanted.episode('Shows', 1), wanted.episode('Shows', 2)],
      ];
      await wanted.pump(tester);
      expect(find.textContaining('missing'), findsNothing);
      expect(_tab('Not here yet'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('names movies below their cutoff on the other tab', (
      tester,
    ) async {
      final wanted = await WantedHarness.start(tester, names: ['Films']);
      wanted.server('Films')
        ..cutoff = [
          [wanted.movie('Films', 5, state: ItemState.downloaded)],
        ]
        ..cutoffTotal = 3;
      await wanted.pump(tester);
      expect(_tab('Could look better 3'), findsOneWidget);

      await tester.tap(_tab('Could look better 3'));
      await tester.pumpAndSettle();
      expect(find.text('3 movies could look better'), findsOneWidget);
      expect(find.byIcon(Icons.incomplete_circle), findsWidgets);
      await wanted.stop(tester);
    });

    testWidgets('follows the filter in force', (tester) async {
      final wanted = await WantedHarness.start(tester, names: ['Shows']);
      final server = wanted.server('Shows')
        ..controlled = true
        ..missing = [
          [wanted.episode('Shows', 1)],
          [wanted.episode('Shows', 2)],
        ]
        ..missingTotal = 40;
      await wanted.pump(tester);
      expect(find.text('40 episodes missing'), findsOneWidget);

      server
        ..missing = [
          [wanted.episode('Shows', 9, monitored: false)],
          [wanted.episode('Shows', 10, monitored: false)],
        ]
        ..missingTotal = 7;
      await _choose(tester, 'Filter: Monitored', 'Unmonitored');
      expect(server.queries.last.monitored, isFalse);
      expect(find.text('7 episodes missing'), findsOneWidget);
      expect(find.text('40 episodes missing'), findsNothing);
      expect(_tab('Not here yet 7'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('keeps the saved count, with its age, when a read fails', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final wanted = await WantedHarness.start(tester, names: ['Shows']);
      final server = wanted.server('Shows')
        ..missing = [
          [wanted.episode('Shows', 1)],
          [wanted.episode('Shows', 2)],
        ]
        ..missingTotal = 12;
      await wanted.pump(tester);
      expect(find.text('12 episodes missing'), findsOneWidget);

      server.failure = const Unreachable();
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.text('12 episodes missing, as last read'), findsOneWidget);
      expect(find.text('12 episodes missing'), findsNothing);
      expect(find.byIcon(Icons.history), findsWidgets);
      expect(_spoken('Not here yet, 12, as last read'), findsOneWidget);

      server.failure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('12 episodes missing'), findsOneWidget);
      expect(find.byType(StaleNotice), findsNothing);
      semantics.dispose();
      await wanted.stop(tester);
    });

    testWidgets('never claims a count for a list that failed at first', (
      tester,
    ) async {
      final wanted = await WantedHarness.start(tester, names: ['Shows']);
      wanted.server('Shows')
        ..failure = const Unreachable()
        ..missingTotal = 99;
      await wanted.pump(tester);
      expect(find.textContaining('99'), findsNothing);
      expect(find.textContaining('missing'), findsNothing);
      expect(_tab('Not here yet'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('is shown for each service, and the tab adds them up', (
      tester,
    ) async {
      final wanted = await WantedHarness.start(tester);
      wanted.server('Films')
        ..missing = [
          [wanted.movie('Films', 1)],
          [wanted.movie('Films', 2)],
        ]
        ..missingTotal = 5;
      wanted.server('Shows')
        ..missing = [
          [wanted.episode('Shows', 1)],
          [wanted.episode('Shows', 2)],
        ]
        ..missingTotal = 30;
      await wanted.pump(tester);
      expect(find.text('5 movies missing'), findsOneWidget);
      expect(find.text('30 episodes missing'), findsOneWidget);
      expect(_tab('Not here yet 35'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('is left off the tab when one service has no count', (
      tester,
    ) async {
      final wanted = await WantedHarness.start(tester);
      wanted.server('Films')
        ..missing = [
          [wanted.movie('Films', 1)],
          [wanted.movie('Films', 2)],
        ]
        ..missingTotal = 5;
      wanted.server('Shows').missing = [
        [wanted.episode('Shows', 1)],
        [wanted.episode('Shows', 2)],
      ];
      await wanted.pump(tester);
      expect(find.text('5 movies missing'), findsOneWidget);
      expect(_tab('Not here yet'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('says how many are selected of the whole list', (tester) async {
      final wanted = await WantedHarness.start(tester, names: ['Shows']);
      wanted.server('Shows')
        ..missing = [
          [wanted.episode('Shows', 1), wanted.episode('Shows', 2)],
          [wanted.episode('Shows', 3)],
        ]
        ..missingTotal = 412;
      await wanted.pump(tester);
      await startSelecting(tester);
      expect(find.text('0 selected of 412'), findsOneWidget);

      await tester.tap(find.text('S01E01 · Pilot'));
      await tester.pump();
      expect(find.text('1 selected of 412'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('says only how many are selected when the total is not '
        'known', (tester) async {
      final wanted = await WantedHarness.start(tester, names: ['Shows']);
      wanted.server('Shows').missing = [
        [wanted.episode('Shows', 1)],
        [wanted.episode('Shows', 2)],
      ];
      await wanted.pump(tester);
      await startSelecting(tester);
      expect(find.text('0 selected'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('is marked as last read after a removal outside the loaded '
        'rows, until a read confirms it', (tester) async {
      final wanted = await WantedHarness.start(tester, names: ['Shows']);
      final server = wanted.server('Shows')
        ..missing = [
          [wanted.episode('Shows', 1)],
          [wanted.episode('Shows', 2)],
        ]
        ..missingTotal = 412;
      await wanted.pump(tester);
      expect(find.text('412 episodes missing'), findsOneWidget);

      await wanted.removed('Shows', MediaKind.episode, 77);
      await tester.pumpAndSettle();
      expect(find.text('412 episodes missing, as last read'), findsOneWidget);
      expect(find.text('412 episodes missing'), findsNothing);

      server.missingTotal = 411;
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(find.text('411 episodes missing'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('lowers the count by a removed loaded row and stays fresh', (
      tester,
    ) async {
      final wanted = await WantedHarness.start(tester, names: ['Shows']);
      wanted.server('Shows')
        ..missing = [
          [wanted.episode('Shows', 1), wanted.episode('Shows', 2)],
          [wanted.episode('Shows', 3)],
        ]
        ..missingTotal = 412;
      await wanted.pump(tester);
      await wanted.removed('Shows', MediaKind.episode, 1);
      await tester.pumpAndSettle();
      expect(find.text('411 episodes missing'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('reads the other tab again when one tab is refreshed', (
      tester,
    ) async {
      final wanted = await WantedHarness.start(tester, names: ['Films']);
      final server = wanted.server('Films')
        ..missing = [
          [wanted.movie('Films', 1)],
        ]
        ..missingTotal = 4
        ..cutoff = [
          [wanted.movie('Films', 2, state: ItemState.downloaded)],
        ]
        ..cutoffTotal = 16;
      await wanted.pump(tester);
      expect(_tab('Could look better 16'), findsOneWidget);

      server
        ..cutoffTotal = 20
        ..missingTotal = 5;
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(_tab('Not here yet 5'), findsOneWidget);
      expect(_tab('Could look better 20'), findsOneWidget);
      await wanted.stop(tester);
    });

    testWidgets('stays fresh while Show more is read', (tester) async {
      final semantics = tester.ensureSemantics();
      final wanted = await WantedHarness.start(tester, names: ['Shows']);
      final server = wanted.server('Shows')
        ..missing = [
          [wanted.episode('Shows', 1)],
          [wanted.episode('Shows', 2)],
        ]
        ..missingTotal = 412;
      await wanted.pump(tester);

      server.held = Completer<void>();
      await tester.tap(find.text('Show more'));
      await step(tester);
      expect(find.text('412 episodes missing'), findsOneWidget);
      expect(find.textContaining('as last read'), findsNothing);
      expect(find.byIcon(Icons.history), findsNothing);
      expect(_spoken('Not here yet, 412'), findsOneWidget);

      server.held!.complete();
      await tester.pumpAndSettle();
      semantics.dispose();
      await wanted.stop(tester);
    });

    testWidgets('names the kind of a saved zero from the service', (
      tester,
    ) async {
      final wanted = await WantedHarness.start(tester, names: ['Shows']);
      final server = wanted.server('Shows')
        ..controlled = true
        ..missingTotal = 0;
      await wanted.pump(tester);

      server.failure = const Unreachable();
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(find.text('0 episodes missing, as last read'), findsOneWidget);
      expect(find.textContaining('items'), findsNothing);
      await wanted.stop(tester);
    });

    testWidgets('builds only the rows in view of a long list', (tester) async {
      final wanted = await WantedHarness.start(
        tester,
        names: ['Shows'],
        size: const Size(400, 800),
      );
      wanted.server('Shows')
        ..missing = [
          [for (var i = 1; i <= 200; i++) wanted.episode('Shows', i)],
          [wanted.episode('Shows', 201)],
        ]
        ..missingTotal = 5000;
      await wanted.pump(tester);
      final tiles = find.text('The Show', skipOffstage: false);
      expect(tiles, findsWidgets);
      expect(tiles.evaluate().length, lessThan(200));
      expect(find.text('5,000 episodes missing'), findsOneWidget);
      await wanted.stop(tester);
    });
  });

  for (final scale in [1.0, 2.0, 3.0]) {
    for (final black in [false, true]) {
      testWidgets('fits 320 dp at ${(scale * 100).round()}% text, '
          '${black ? 'true black' : 'light and dark'}', (tester) async {
        final semantics = tester.ensureSemantics();
        if (black) {
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        final wanted = await WantedHarness.start(
          tester,
          names: ['A Very Long Service Name That Must Wrap'],
          size: const Size(320, 2400),
        );
        wanted.server('A Very Long Service Name That Must Wrap')
          ..missing = [
            [wanted.episode('A Very Long Service Name That Must Wrap', 1)],
            [wanted.episode('A Very Long Service Name That Must Wrap', 2)],
          ]
          ..missingTotal = 1234567;
        await wanted.pump(tester, textScale: scale, trueBlack: black);

        expect(tester.takeException(), isNull);
        expectTextFits(find.textContaining('1,234,567 episodes missing'));
        expect(_spoken('Not here yet, 1,234,567'), findsOneWidget);
        await expectAccessibleThroughout(tester, bothThemes: !black, pages: 40);
        semantics.dispose();
        await wanted.stop(tester);
      });
    }
  }
}
