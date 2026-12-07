library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'support.dart';

Finder _tile(String label) => find.widgetWithText(ListTile, label);

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(_tile(label));
  await tester.pumpAndSettle();
}

Future<void> _confirm(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(FilledButton, label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'a music service says artists and albums, never series or movies',
    (tester) async {
      final harness = await CommandsHarness.start(tester, music: true);
      await harness.pump(tester);

      expect(find.text('Update all'), findsOneWidget);
      expect(
        find.text(
          'Refresh every artist from its metadata source and scan its folder.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Search for every missing monitored album.'),
        findsOneWidget,
      );
      expect(find.textContaining('series'), findsNothing);
      expect(find.textContaining('movie'), findsNothing);
      expect(find.textContaining('episode'), findsNothing);
      expect(harness.commands.started, isEmpty);
      await harness.stop(tester);
    },
  );

  testWidgets('Update all asks about artists and sends RefreshAll once', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester, music: true);
    await harness.pump(tester);

    await _tap(tester, 'Update all');

    expect(find.text('Update all artists?'), findsOneWidget);
    expect(find.textContaining('every artist'), findsWidgets);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(harness.commands.started, isEmpty);

    await _tap(tester, 'Update all');
    await _confirm(tester, 'Update all');
    expect(harness.commands.started, [LibraryCommand.refreshAll]);
    expect(find.text('Update all started on Songs.'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('RSS sync names wanted albums and its cost', (tester) async {
    final harness = await CommandsHarness.start(tester, music: true);
    await harness.pump(tester);

    await _tap(tester, 'RSS sync');

    expect(find.text('Run an RSS sync?'), findsOneWidget);
    expect(find.textContaining('a wanted album'), findsOneWidget);
    await _confirm(tester, 'Run RSS sync');
    expect(harness.commands.started, [LibraryCommand.rssSync]);
    await harness.stop(tester);
  });

  testWidgets('Search all missing says how many albums and the cost', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester, music: true);
    harness.commands.missing = 312;
    await harness.pump(tester);

    await _tap(tester, 'Search all missing');

    expect(find.text('Search all missing albums?'), findsOneWidget);
    expect(
      find.textContaining('each of the 312 missing monitored albums'),
      findsOneWidget,
    );
    expect(find.textContaining('daily search and grab limits'), findsOneWidget);
    expect(harness.commands.started, isEmpty);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(harness.commands.started, isEmpty);
    await harness.stop(tester);
  });

  testWidgets('Search all missing says one album in the singular', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester, music: true);
    harness.commands.missing = 1;
    await harness.pump(tester);

    await _tap(tester, 'Search all missing');

    expect(
      find.textContaining('the 1 missing monitored album '),
      findsOneWidget,
    );
    await harness.stop(tester);
  });

  testWidgets('Search all missing says so when the number is not known', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester, music: true);
    harness.commands.missingFailure = const Unreachable();
    await harness.pump(tester);

    await _tap(tester, 'Search all missing');

    expect(find.textContaining('could not be read'), findsOneWidget);
    expect(find.textContaining('every missing monitored album'), findsWidgets);
    await _confirm(tester, 'Search all missing');
    expect(harness.commands.started, [LibraryCommand.searchMissing]);
    await harness.stop(tester);
  });

  testWidgets('Search all missing with nothing missing asks nothing', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester, music: true);
    harness.commands.missing = 0;
    await harness.pump(tester);

    await _tap(tester, 'Search all missing');

    expect(
      find.text(
        'Songs has no missing monitored albums, so there is nothing to '
        'search for.',
      ),
      findsOneWidget,
    );
    expect(find.byType(FilledButton), findsNothing);
    expect(harness.commands.started, isEmpty);
    await harness.stop(tester);
  });

  testWidgets('a command the server already runs is shown running and held', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester, music: true);
    harness.commands.running[LibraryCommand.searchMissing] = serverTask(
      9,
      LibraryCommand.searchMissing,
    );
    await harness.pump(tester);

    expect(
      tester.widget<ListTile>(_tile('Search all missing')).enabled,
      isFalse,
    );
    expect(find.text('Running'), findsOneWidget);
    expect(harness.commands.started, isEmpty);
    await harness.stop(tester);
  });

  for (final (width, scale) in [(320.0, 2.0), (400.0, 1.0)]) {
    for (final trueBlack in [false, true]) {
      testWidgets('the music commands are accessible at ${width.round()} dp, '
          'text ${scale}x${trueBlack ? ', true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await CommandsHarness.start(
          tester,
          size: Size(width, 640),
          music: true,
        );
        harness.commands.running[LibraryCommand.refreshAll] = serverTask(
          7,
          LibraryCommand.refreshAll,
        );
        await harness.pump(tester, textScale: scale, trueBlack: trueBlack);

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, pages: 8);
        semantics.dispose();
        await harness.stop(tester);
      });
    }
  }

  for (final trueBlack in [false, true]) {
    testWidgets('the long search confirmation is accessible at 320 dp and '
        '200% text${trueBlack ? ', in true black' : ''}', (tester) async {
      final semantics = tester.ensureSemantics();
      final harness = await CommandsHarness.start(
        tester,
        size: const Size(320, 640),
        music: true,
      );
      await harness.pump(tester, textScale: 2, trueBlack: trueBlack);
      await tester.ensureVisible(_tile('Search all missing'));
      await tester.pumpAndSettle();
      await _tap(tester, 'Search all missing');

      expect(
        find.textContaining('daily search and grab limits'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await expectAccessibleThroughout(tester, pages: 30);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(harness.commands.started, isEmpty);
      semantics.dispose();
      await harness.stop(tester);
    });
  }
}
